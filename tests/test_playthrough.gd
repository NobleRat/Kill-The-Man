extends SceneTree

# Run with a rendering driver and -- --capture-route to record the visual checks.
var failures := 0
var game
var player
var activations := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func capture(label: String) -> void:
	if "--capture-route" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png("res://.godot/route_%s.png" % label) == OK, "Could not capture " + label)


func walk_to(x: float, right: bool, jumps: Array = []) -> void:
	var key := "move_right" if right else "move_left"
	var next := 0
	Input.action_press(key)
	for tick in 540:
		await physics_frame
		var pos: float = player.global_position.x
		if (pos >= x if right else pos <= x):
			break
		if next < jumps.size() and (pos >= jumps[next] if right else pos <= jumps[next]):
			Input.action_press("jump")
			next += 1
		elif Input.is_action_pressed("jump") and player.velocity.y >= 0:
			Input.action_release("jump")
	Input.action_release(key)
	Input.action_release("jump")
	check(absf(player.position.x - x) < 10.0, "Walk failed near x = %s, at %s" % [x, player.position])


func cross_door(right: bool) -> void:
	var old_room := game.current_id as StringName
	var key := "move_right" if right else "move_left"
	Input.action_press(key)
	for tick in 250:
		await physics_frame
		if game.current_id != old_room and not game.transitioning:
			break
	Input.action_release(key)
	check(game.current_id != old_room and game.player == player, "Door must carry the same player")
	check(player._health == 10, "Door must not refill HP")


func run() -> void:
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	game.checkpoint_activated.connect(func(_room, _entry): activations += 1)
	player = game.player
	for i in 10:
		await physics_frame
	await capture("start")
	# Put the player one guard hit from death, then use only movement inputs.
	player.take_hit(90, Vector2.ZERO, 0.0)
	await walk_to(1250, true, [500])
	await capture("pit")
	await walk_to(2180, true, [1392])
	await capture("east")
	await cross_door(true)
	await capture("west")
	await walk_to(820, true)
	await capture("unlit")
	await walk_to(1170, true, [845])
	for i in 25:
		await physics_frame
	check(activations == 1 and game.current_room.get_node("Checkpoint").active, "Beacon must activate by contact")
	check(game.checkpoint_room == &"sanctum" and game.checkpoint_entry == &"Beacon", "Store stable IDs")
	check(player._health == 10, "Lighting the checkpoint should not heal")
	await capture("lit")
	await walk_to(310, false)
	await cross_door(false)

	var bridge = game.current_room
	var guard = bridge.get_node("Guard")
	check(guard.fall_limit == bridge.fall_y and player.fall_limit == bridge.fall_y, "Both actors must use room fall depth")
	await walk_to(1520, false)
	for i in 60:
		await physics_frame
		if player.position.x > 2100:
			break
	check(player.position.distance_to(bridge.entry(&"East").global_position) < 1.0, "Pit returns locally to East")
	check(game.current_room == bridge and bridge.get_node("Guard") == guard, "Pit preserves the encounter")
	check(player._health == 10 and game.checkpoint_room == &"sanctum", "Pit preserves HP and global checkpoint")
	check(root.get_visible_rect().has_point(root.canvas_transform * player.position), "Camera follows the pit return")
	await capture("returned")

	await walk_to(1050, false, [1648])
	await capture("guard")
	for i in 300:
		await physics_frame
		if player.is_dead():
			break
	check(player.is_dead(), "Guard must be able to kill the returning player")
	for i in 120:
		await physics_frame
		if not player.is_dead() and not game.transitioning:
			break
	check(game.current_id == &"sanctum" and game.current_entry == &"Beacon", "Death returns across rooms to the beacon")
	check(player == game.player and player._health == player.max_health, "Same player revives at full HP")
	check(not is_instance_valid(guard), "Previous encounter must be gone")
	check(player.position.distance_to(Vector2(1200, 416)) < 1.0, "Death spawn must be exact")
	check(root.get_visible_rect().has_point(root.canvas_transform * player.position), "Camera follows death return")
	for i in 6:
		await physics_frame
	check(activations == 1 and game.current_room.get_node("Checkpoint").active, "Respawn must not reactivate the beacon")
	await capture("revived")
	print("PLAYTHROUGH TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
