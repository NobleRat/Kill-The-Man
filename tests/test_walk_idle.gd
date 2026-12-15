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
	check(body._locomotion_frames.size() == 16 and body._walk_frames.size() == 12, "Legacy idle atlas and twelve full-body walk poses must load")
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
		walk_seen[body._current_locomotion] = true
	check(walk_seen.size() == 12 and walk_seen.has(8) and walk_seen.has(19), "Walk must use all twelve full-body poses")
	# Velocity without displacement must not animate walking (e.g. blocked by a wall).
	body.update_animation(0.05)
	check(body._current_locomotion < 8 and body._current_locomotion >= 0, "Blocked movement must return to idle")
	check(body._walk_distance == 0.0, "Stopping must reset the stride")
	body._walk_distance = 0.0
	player.position.x += 60.0
	body.update_animation(0.2)
	var slow_frame: int = body._current_locomotion
	body._walk_distance = 0.0
	player.position.x += 60.0
	body.update_animation(0.05)
	check(body._current_locomotion == slow_frame, "Equal distance must select equal gait phase at different speeds")
	player._on_sword_turn_requested(-1.0)
	player.velocity.x = -200.0
	player.position.x -= 12.0
	body.update_animation(0.05)
	check(body._current_locomotion >= 8 and player.get_node("Visual").scale.x == -1.5, "Walking left must preserve facing and model scale")
	for i in 20:
		body._apply_locomotion(i)
		var hand: Vector2 = body.LOCOMOTION_HANDS[i] if i < 8 else body.WALK_HANDS[i - 8]
		var expected: Vector2 = body.position + (hand + body.offset) * body.scale
		check(expected.distance_to(sword.position + sword._blade.position) < 0.01, "Sword grip must track the walking hand")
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
