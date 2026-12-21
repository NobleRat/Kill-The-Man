extends SceneTree
## Fixed input for gameplay-scale movie comparisons. No Run or save writer.
## Tick numbers and jump measurements come from the 550d280 player at 60 Hz.

const PRESS := {
	24: &"move_right", 168: &"move_left", 236: &"move_right", 314: &"move_right",
	315: &"jump", 375: &"attack", 389: &"attack", 403: &"attack",
	452: &"move_left", 468: &"dash",
}
const RELEASE := {
	144: &"move_right", 236: &"move_left", 294: &"move_right", 338: &"jump",
	376: &"attack", 390: &"attack", 404: &"attack", 437: &"move_right", 469: &"dash", 497: &"move_left",
}

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var room = load("res://levels/rooms/village.tscn").instantiate()
	# Keep the real street, camera and controller. Isolate this run from combat AI.
	room.get_node("Guard").process_mode = Node.PROCESS_MODE_DISABLED
	room.get_node("Watchyard").process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(room)
	var player = load("res://player/player.tscn").instantiate()
	player.position = Vector2(1730, 479)
	root.add_child(player)
	player.get_node("Camera2D").reset_smoothing()
	var sword = player.get_node("Visual/Sword")
	var body = player.get_node("Visual/Body")
	var phase: int = sword.Phase.READY
	var changes: Array[int] = []
	var start := Vector2.ZERO
	var apex := INF
	var dash_ticks := 0
	for i in 16:
		await physics_frame
	for tick in 515:
		if tick in RELEASE:
			Input.action_release(RELEASE[tick])
		if tick in PRESS:
			Input.action_press(PRESS[tick])
		await physics_frame
		if sword._phase != phase:
			changes.append(tick)
			phase = sword._phase
		if player._is_dashing():
			dash_ticks += 1
			check(body.action == &"dash" and not body.visible and body._dash.visible, "Dash must own the body on every active tick")
		elif phase != sword.Phase.READY:
			check(body.action == &"attack" and body.frame >= body.COMBO, "Sword and body must share attack timing")
		match tick:
			24:
				check(player.velocity.x > 0 and body.action == &"run" and body.frame == body.PUSH, "Move and animate on first input")
			31:
				check(is_equal_approx(player.velocity.x, 330.0), "Acceleration must reach full speed in eight ticks")
			150:
				check(player.velocity.x == 0.0, "Stopping animation must not prolong braking")
			167:
				check(body.action == &"idle" and body.frame < body.PUSH, "Must return to idle after stopping")
			236:
				check(player.facing_direction() == 1 and player.velocity.x < 0.0, "Turn immediately while braking")
			314:
				start = player.position
			315:
				check(not player.is_on_floor() and body.frame == body.AIR, "Jump must interrupt the first step")
			355:
				check(player.is_on_floor() and body.action == &"land", "Land on the original tick")
				check(absf(player.position.x - start.x - 205.905) < 0.1, "Jump distance must be unchanged")
				check(absf(start.y - apex - 205.855) < 0.1, "Jump height must be unchanged")
			469:
				check(player._is_dashing(), "Dash response must be unchanged")
		apex = minf(apex, player.position.y)
	check(changes == [376, 380, 385, 390, 394, 399, 404, 419, 424, 438],
		"Preserve every windup, active, recovery and ready tick in the buffered combo")
	check(dash_ticks == 10, "Dash duration must be unchanged")
	player.free()
	room.free()
	print("WALK REPLAY TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
