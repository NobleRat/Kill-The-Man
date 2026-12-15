extends "res://tests/route_driver.gd"

var activations := 0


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
