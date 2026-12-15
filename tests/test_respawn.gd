extends SceneTree

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func tap_jump() -> void:
	var jump := InputEventAction.new()
	jump.action = "jump"
	jump.pressed = true
	root.push_input(jump)
	jump.pressed = false
	root.push_input(jump)


func run() -> void:
	change_scene_to_file("res://levels/test_level.tscn")
	await scene_changed
	var player = current_scene.get_node("Player")
	var camera: Camera2D = player.get_node("Camera2D")
	var spawn: Vector2 = player.global_position
	await physics_frame
	await physics_frame

	# Fall through the real gap long enough for the camera to follow.
	player.global_position = Vector2(2475, spawn.y)
	for tick in 90:
		await physics_frame
		if player.global_position.y >= player.fall_limit - 60.0:
			break
	check(player.global_position.y >= player.fall_limit - 60.0, "Must reach the bottom of the pit")
	check(camera.get_screen_center_position().x > 2000.0, "Camera must have followed the fall")

	# A tap with no air jumps left would normally buffer until landing.
	player._air_jumps_left = 0
	tap_jump()
	check(player._jump_buffer_timer > 0.0 and not Input.is_action_pressed("jump"), "Released tap must be buffered before respawn")
	for tick in 8:
		await physics_frame
		if player.global_position.is_equal_approx(spawn):
			break
	check(player.global_position.is_equal_approx(spawn), "Fall must return to the original spawn")
	check(camera.get_screen_center_position().distance_to(camera.global_position) < 1.0, "Camera must snap on the first respawn tick")
	check(root.get_visible_rect().has_point(root.canvas_transform * spawn), "Spawn must be visible immediately")
	check(camera.position_smoothing_enabled, "Normal camera smoothing must stay enabled")
	check(player._jump_buffer_timer <= 0.0, "Respawn must discard the old tap")
	await physics_frame
	check(camera.get_screen_center_position().distance_to(camera.global_position) < 1.0, "Camera must stay at spawn")
	for tick in 9:
		await physics_frame
	check(player.is_on_floor() and player.velocity.y == 0.0, "A released jump must not launch the player at spawn")

	# A held input should still trigger the existing automatic jump.
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	check(player.velocity.y < 0.0, "Holding jump on the ground must still auto-jump")

	# The very same tap just before an ordinary landing must still work.
	player._air_jumps_left = 0
	for tick in 60:
		await physics_frame
		if player.velocity.y > 0.0 and player.global_position.y >= spawn.y - 30.0:
			break
	check(not player.is_on_floor() and player.velocity.y > 0.0, "Test must tap before landing")
	tap_jump()
	for tick in 6:
		await physics_frame
	check(player.velocity.y < 0.0, "Normal jump buffering must still work")

	print("RESPAWN TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
