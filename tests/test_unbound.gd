extends SceneTree
## Live player, no save writer. Sample the rendered pose after Sword's physics tick.

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	# A Window reads the desktop pointer. A private viewport accepts exact local aim.
	var stage := SubViewport.new()
	stage.size = Vector2i(1152, 648)
	root.add_child(stage)
	var room = load("res://levels/rooms/village.tscn").instantiate()
	for path in ["Guard", "Watchyard"]:
		room.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	stage.add_child(room)
	var player = load("res://player/player.tscn").instantiate()
	player.position = Vector2(1540, 479)
	stage.add_child(player)
	var body = player.get_node("Visual/Body")
	for i in 16:
		await physics_frame
	check(body.get_script().resource_path == "res://player/unbound_visual.gd" and not player._sword._blade.visible,
		"Default Player must show Unbound V without the old blade")
	if failures == 0:
		await check_motion(player, body)
		await check_combo(player, body, Vector2.RIGHT)
		await check_combo(player, body, Vector2(-1, -0.45))
	stage.free()
	print("UNBOUND TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func check_motion(player, body) -> void:
	var flames := {}
	var idle := {}
	for i in 60:
		await physics_frame
		check(body.action == &"idle" and body.visible, "Resting pose")
		flames[body.flame_frame] = true
		idle[body.frame] = true
	check(flames.size() == 12 and idle.size() > 4, "Independent flame and armor motion at rest")
	var hitbox: Transform2D = player._sword._hitbox.transform
	for direction in [&"move_right", &"move_left"]:
		Input.action_press(direction)
		var poses := {}
		for i in 52:
			await physics_frame
			if i >= 20:
				check(body.action == &"run", "Sustained motion must use the run")
				poses[body.frame] = true
				check(signf(body.global_transform.x.x) == player.facing_direction(), "Single mirror")
				check(player._sword._hitbox.transform == hitbox, "Gait must not drive damage geometry")
		Input.action_release(direction)
		check(poses.size() == 24, "Each facing must expose the full running stride")
	for i in 24:
		await physics_frame
	check(body.action == &"idle", "Braking must settle into rest")


func check_combo(player, body, aim: Vector2) -> void:
	var sword = player._sword
	var hits := {}
	var tips := {}
	var flames := {}
	var first: int = body.flame_frame
	for tick in 72:
		var mouse := InputEventMouseMotion.new()
		mouse.position = sword.get_global_transform_with_canvas().origin + aim * 240.0
		player.get_viewport().push_input(mouse, true)
		if tick in [0, 14, 28]:
			Input.action_press(&"attack")
		if tick in [1, 15, 29]:
			Input.action_release(&"attack")
		await physics_frame
		if sword._phase == sword.Phase.READY:
			continue
		check(body.action == &"attack" and body.frame >= body.COMBO, "Combo must own the visible pose")
		check(not sword._blade.visible and body.visible, "No sword during fractured strikes")
		flames[body.flame_frame] = true
		if sword._phase == sword.Phase.ACTIVE:
			var swing: int = sword._swing_index
			if not hits.has(swing):
				hits[swing] = body.frame - body.COMBO
			check(is_equal_approx(body.arc_transform.get_rotation(), sword._hitbox.rotation), "Plates follow the sampled aim")
			check(signf(body.global_transform.x.x) == signf(aim.x), "One mirror in combat")
			if body.frame - body.COMBO == [6, 22, 52][swing]:
				tips[swing] = true
				check_tip(sword, body, swing)
	check(hits == {0: 5, 1: 21, 2: 48}, "Downcut, rise and shatter must start on their active keys")
	check(tips.size() == 3, "Check peak reach for all three strikes")
	check(flames.size() == 12 and body.flame_frame == (first + 18) % 12, "No flame reset across the combo")
	check(body.action != &"attack" and body.frame < body.COMBO, "Recall must return control to movement")


func check_tip(sword, body, swing: int) -> void:
	# Leading opaque edges, in atlas pixels relative to the feet. Test in hitbox space
	# so the same check catches a displaced pivot, bad mirror or wrong angle.
	var tip: Vector2 = [Vector2(237, -102), Vector2(236, -129), Vector2(208, -159)][swing]
	var shape: CollisionShape2D = sword._hitbox.get_node("CollisionShape2D")
	var point := shape.to_local(body.to_global(body.arc_transform * tip))
	var half: Vector2 = shape.shape.size * 0.5
	check(absf(point.y) <= half.y and point.x <= half.x and point.x >= half.x - 1.0,
		"Swing %s: visible tip %s must reach, not overshoot, the damage edge %s" % [swing, point, half.x])
