extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func make_block(at: Vector2, size: Vector2) -> StaticBody2D:
	var block := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	block.position = at
	block.add_child(collider)
	root.add_child(block)
	return block

func run() -> void:
	var floor_body := make_block(Vector2(0, 10), Vector2(4000, 20))
	var player = load("res://player/player.tscn").instantiate()
	# These grip and boot checks target the original spectral walk only.
	player.get_node("Visual/Body").set_script(load("res://player/combo_visual.gd"))
	player.position = Vector2(0, -2)
	root.add_child(player)
	player.set_physics_process(false)
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	body.set_physics_process(false)
	sword.set_physics_process(false)
	for i in 5:
		await physics_frame
		player.velocity = Vector2(0, 200)
		player.move_and_slide()
		body.update_animation(1.0 / 60.0)
	body.update_animation(0.2)
	check(body._locomotion_frames.size() == 8 and body._walk_skins.size() == 8, "Each flame cell must work at rest and in motion")
	var idle_seen := {}
	for i in 100:
		body.update_animation(1.0 / 60.0)
		idle_seen[body._current_locomotion] = true
	check(idle_seen.size() == 8 and not idle_seen.has(-1), "Idle must cycle through eight flame poses")
	var walk_seen := {}
	player.velocity.x = 200.0
	for i in 40:
		player.position.x += 10.0
		body.update_animation(0.05)
		walk_seen[int(12 * body._walk_distance / body.walk_cycle_distance)] = true
	check(walk_seen.size() == 12, "Walking must pass through the entire stride")
	# Velocity without displacement must not animate walking (e.g. blocked by a wall).
	var stopped: float = body._walk_distance
	body.update_animation(0.05)
	check(body._walk_distance == stopped and body._step == 0.0, "A blocked stride must immediately stop advancing")
	body.update_animation(0.05)
	check(body._current_locomotion < 8 and body._current_locomotion >= 0, "Blocked movement must settle into idle")
	check(body._walk_distance == 0.0, "Stopping must reset the stride")
	check_interrupted_stops(body)
	player.position.x += 60.0
	body.update_animation(0.2)
	var slow_phase: float = body._walk_distance
	body._apply_locomotion(0)
	player.position.x += 60.0
	body.update_animation(0.05)
	check(is_equal_approx(body._walk_distance, slow_phase), "Equal distance must select equal gait phase at different speeds")
	player._on_sword_turn_requested(-1.0)
	player.position.x += 3.0
	body.update_animation(0.05)
	check(is_equal_approx(body._walk_distance, slow_phase - 3.0), "Braking after a reversal must respect signed travel")
	player.velocity.x = -200.0
	player.position.x -= 12.0
	body.update_animation(0.05)
	check(body._current_locomotion >= 8 and player.get_node("Visual").scale.x == -1.5, "Walking left must preserve facing and model scale")
	check(is_equal_approx(body._walk_distance, slow_phase + 9.0), "New direction must continue the stride without resetting")
	for i in 8:
		body._apply_locomotion(i)
		var hand: Vector2 = body.LOCOMOTION_HANDS[i]
		var expected: Vector2 = body.position + (hand + body.offset) * body.scale
		check(expected.distance_to(sword.position + sword._blade.position) < 0.01, "Sword grip must track the walking hand")
	player.position.x -= 10.0
	body.update_animation(0.05)
	player._jump(player.jump_speed)
	await physics_frame
	player.move_and_slide()
	body.update_animation(0.01)
	check(body._current_locomotion == -1 and body._current_movement == 0, "Jump must override locomotion")
	sword.request_attack()
	sword._physics_process(0.001)
	body.update_animation(0.01)
	check(body._current_frame == 4 and body._current_locomotion == -1, "Air attack must retain combo priority")
	sword.cancel_attack()
	player._start_dash()
	check(body._current_movement == 4 and body._current_locomotion == -1, "Dodge must override walking and idle")
	check(not body.is_processing() and body._walk_weight == 0.0, "Priority poses must cancel all in-between walk drawing")
	player._end_dash()
	player.position = Vector2(0, -1)
	player._on_sword_turn_requested(1.0)
	var wall := make_block(Vector2(200, -100), Vector2(10, 200))
	for i in 60:
		await physics_frame
		player.velocity = Vector2(330, 200)
		player.move_and_slide()
		body.update_animation(1.0 / 60.0)
	check(player.is_on_wall(), "Real collision must reach test wall")
	check(body._current_locomotion >= 0 and body._current_locomotion < 8, "Real wall contact must stop foot cycling")
	player.free()
	wall.free()
	floor_body.free()
	print("WALK / IDLE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func check_interrupted_stops(body) -> void:
	# Resume at each of the five intermediate settling ticks, including when
	# the boots are passing and the choice of front foot is about to change.
	var biggest := 0.0
	for i in 32:
		for pause in range(1, 6):
			body._walk(1.0, 0.1)
			body._walk_distance = body.walk_cycle_distance * i / 32.0
			body._walk(0.1, 0.1)
			for tick in pause:
				body._walk(0.0, 1.0 / 60.0)
			var before: Array = body._walk_pose.boots.duplicate()
			body._walk(0.72, 1.0 / 60.0)
			for leg in 2:
				var delta: float = before[leg].origin.distance_to(body._walk_pose.boots[leg].origin)
				biggest = maxf(biggest, delta * body._unit())
			body._apply_locomotion(0)
	check(biggest < 7.0, "Restarting a step must not snap either foot into a new stance")
