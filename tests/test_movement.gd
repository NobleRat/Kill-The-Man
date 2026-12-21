extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(2000, 20)
	floor_shape.shape = rectangle
	floor_body.position.y = 10.0
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.position = Vector2(0, -2)
	player.auto_jump = false
	player.set_physics_process(false)
	var body = player.get_node("Visual/Body")
	var sword = player.get_node("Visual/Sword")
	var visual = player.get_node("Visual")
	body.set_physics_process(false)
	sword.set_physics_process(false)
	for i in 5:
		await physics_frame
		player.velocity = Vector2(0, 200)
		player.move_and_slide()
		body.update_animation(1.0 / 60.0)
	check(player.is_on_floor(), "Test character must stand on real floor")
	check(visual.scale.is_equal_approx(Vector2(1.5, 1.5)), "Base model must be exactly 1.5x")
	check(player.get_node("CollisionShape2D").shape.size == Vector2(42, 96), "Collider must match larger model")
	check(body.LAND - body.AIR == 8 and body.Cels.HEAD.size() == 206, "Air poses and head pivots must load")
	player._jump(player.jump_speed)
	await physics_frame
	player.move_and_slide()
	body.update_animation(0.01)
	check(body.frame == body.AIR, "Takeoff pose must appear")
	player._time_since_jump = 0.12
	player.velocity.y = -500.0
	body.update_animation(0.01)
	check(body.frame == body.AIR + 2, "Rising jump must tuck legs")
	player.velocity.y = 0.0
	body.update_animation(0.01)
	check(body.frame == body.AIR + 4, "Apex must use balanced pose")
	player.velocity.y = 400.0
	body.update_animation(0.01)
	check(body.frame == body.AIR + 6, "Fall must extend boots")
	player._air_jumps_left = 1
	player._time_since_jump = 0.2
	player._jump_buffer_timer = 0.1
	player._handle_jump(0.01)
	body.update_animation(0.01)
	check(body.frame == body.AIR, "Double jump must restart takeoff")
	player._air_jump_pose = 0.0
	player.position = Vector2(0, -1)
	for i in 3:
		await physics_frame
		player.velocity = Vector2(0, 200)
		player.move_and_slide()
		body.update_animation(0.01)
	check(body.action == &"land", "Landing must briefly crouch")
	body.update_animation(0.12)
	check(body.action == &"idle", "Landing must recover to idle")
	var dash = player.get_node("Visual/FracturedDash")
	player._start_dash()
	check(dash.visible and dash.pose == 0 and not body.visible, "First dash pose must appear immediately")
	player._dash_timer = player.dash_time * 0.5
	player._update_pose(0.0)
	check(dash.pose == 5, "Mid-dodge must lunge")
	player._dash_timer = player.dash_time * 0.1
	player._update_pose(0.0)
	check(dash.pose == 9, "Late dodge must reassemble")
	player._end_dash()
	body.update_animation(0.01)
	check(body.visible and body.action == &"brake", "Dodge must brake into crouch")
	for i in 14:
		body.update_animation(1.0 / 60.0)
	check(body.action == &"idle", "Dodge recovery must return to idle")
	player._on_sword_turn_requested(-1.0)
	player._update_pose(1.0)
	check(visual.scale.is_equal_approx(Vector2(-1.5, 1.5)), "Facing changes must retain 1.5x size")
	sword.request_attack()
	sword._physics_process(0.001)
	body.update_animation(0.01)
	check(body.frame == body.COMBO and body.scale.is_equal_approx(Vector2.ONE / 3.0) and not sword._blade.visible,
		"Combo must restore its scale and hide the blade after movement")
	sword.cancel_attack()
	player._respawn()
	check(body.action == &"idle" and body.frame == 0, "Respawn must clear movement poses")
	player.free()
	floor_body.free()
	print("MOVEMENT TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
