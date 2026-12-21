extends SceneTree
## Real Player physics, no run, camera driver or save writer.

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var room = load("res://levels/rooms/village.tscn").instantiate()
	room.get_node("Guard").process_mode = Node.PROCESS_MODE_DISABLED
	room.get_node("Watchyard").process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(room)
	var player = load("res://player/player.tscn").instantiate()
	player.position = Vector2(1540, 479)
	root.add_child(player)
	for i in 12:
		await physics_frame
	check(player.is_on_floor(), "Expected the Village street")
	await check_dash(player, 1)
	await check_dash(player, -1)
	await check_interruptions(player)
	player.free()
	room.free()
	print("FRACTURED DASH TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func check_dash(player, side: int) -> void:
	var visual = player.get_node("Visual")
	var body = visual.get_node("Body")
	var sword = visual.get_node("Sword")
	var dash = visual.get_node("FracturedDash")
	check(not dash.visible and dash.use_parent_material, "Start hidden with shared flash material")
	var hitbox: Transform2D = sword.get_node("Hitbox").transform
	var direction := &"move_right" if side == 1 else &"move_left"
	Input.action_press(direction)
	for i in 12:
		await physics_frame
	Input.action_press(&"dash")
	await physics_frame
	Input.action_release(&"dash")
	var start: float = player.position.x
	var flames := {}
	for tick in 10:
		await physics_frame
		check(player._is_dashing() and player.is_invincible(), "Dash must keep its protection")
		check(is_equal_approx(player.velocity.x, side * 1800.0), "Double speed without extending protection")
		check(dash.is_visible_in_tree() and not body.visible and not sword.visible,
			"Fractured armor must replace the body and blade throughout the dash")
		check(sword.locked and sword.get_node("Hitbox").transform == hitbox, "No new attack or reach")
		check(dash.pose == tick, "Wrong armor pose at tick %d" % tick)
		check(dash.global_transform.x.is_equal_approx(Vector2.RIGHT * side), "Mirror exactly once without stretch")
		check(dash.global_transform.y.is_equal_approx(Vector2.DOWN), "Do not shear the armor")
		check(dash.global_position.is_equal_approx(player.global_position), "Use the player's feet")
		flames[dash.flame_frame] = true
	check(absf(player.position.x - start - side * 300.0) < 0.1, "Full dash must travel 300 px in ten ticks")
	check(is_equal_approx(player.dash_invincibility_time, 0.2) and is_equal_approx(player.dash_cooldown, 0.3),
		"Longer reach must not change invincibility or cooldown")
	await physics_frame
	check(not player._is_dashing() and body.visible and sword.visible, "Restore normal visuals immediately")
	check(not dash.visible and flames.size() >= 3, "Reassemble after a moving flame")
	Input.action_release(direction)
	for i in 20:
		await physics_frame


func check_interruptions(player) -> void:
	var dash = player.get_node("Visual/FracturedDash")
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	var street: Vector2 = player.position
	var wall := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 192)
	collider.shape = shape
	wall.add_child(collider)
	wall.position = street + Vector2(-90, -96)
	root.add_child(wall)
	await physics_frame
	player._start_dash()
	for tick in 7:
		await physics_frame
		if player.is_on_wall():
			break
	check(player.is_on_wall() and not player._is_dashing(), "Wall must cut flight short")
	check(not dash.visible and body.visible and sword.visible, "No floating pieces after wall contact")
	wall.free()
	player.place_at(street, true)
	for i in 4:
		await physics_frame
	player._start_dash()
	await physics_frame
	var jump := InputEventAction.new()
	jump.action = &"jump"
	jump.pressed = true
	player._unhandled_input(jump)
	await physics_frame
	check(not dash.visible and body.visible and player.velocity.y < 0 and body.frame == body.AIR,
		"Jump immediately replaces the fractured pose")
	for i in 20:
		await physics_frame
	check(not player.is_on_floor() and player._can_dash(), "Air dash must be available")
	Input.action_press(&"dash")
	await physics_frame
	Input.action_release(&"dash")
	var launch: Vector2 = player.position
	for i in 10:
		await physics_frame
		check(dash.visible and not player.is_on_floor() and player.velocity.y == 0.0, "Airborne dash")
	check(player.position.is_equal_approx(launch + Vector2.LEFT * 300.0), "Double distance in air too")
	player.set_travel_locked(true)
	var pose: int = dash.pose
	var flame: int = dash.flame_frame
	for i in 6:
		await physics_frame
	check(dash.pose == pose and dash.flame_frame == flame, "Travel lock freezes the complete pose")
	player.place_at(street)
	check(not dash.visible and body.visible and sword.visible and not sword.locked, "Placement clears the dash")
	player.set_travel_locked(false)
