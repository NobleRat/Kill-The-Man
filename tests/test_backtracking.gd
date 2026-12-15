extends "res://tests/route_driver.gd"

# Full M2 route. Apart from setting HP for a lethal guard hit, use only inputs.
func run() -> void:
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	player = game.player
	var progress = game.progress
	await settle()
	await capture("m2_start")
	player.take_hit(90, Vector2.ZERO, 0.0)
	await walk_to(32, false)
	await settle()
	check(player.position.x >= 20 and not game.current_room.get_node("WestGate").opened, "Start gate blocks passage")
	await capture("m2_locked")

	# Reach the key by the original upper ledge, pit jump and east door.
	await walk_to(2180, true, [500, 1392])
	await cross_door(true)
	await walk_to(1170, true, [845])
	await settle()
	check(game.checkpoint_entry == &"Beacon", "Activate the original checkpoint")
	await capture("m2_key")
	await walk_to(1570, true)
	await settle()
	check(progress.collected_ids.has(&"sun_key"), "Reach the key beyond the beacon")
	await capture("m2_found")
	await walk_to(1820, true)
	await settle()
	check(game.current_id == &"sanctum" and progress.opened_shortcuts.is_empty(), "Sealed end cannot skip the return")
	await capture("m2_sealed")

	await walk_to(310, false, [1544])
	await cross_door(false)
	await walk_to(164, false, [1648, 1258])
	await settle()
	check(player._health == 10, "Return route should avoid the guard")
	await capture("m2_ready")
	await walk_to(-110, false)
	await settle()
	check(progress.opened_shortcuts.has(&"sun_passage"), "Touching the gate opens the shortcut")
	check(progress.unlocked_abilities.is_empty(), "Opening and gaining Lightstep are separate events")
	await capture("m2_open")
	await walk_to(-210, false)
	await settle()
	check(progress.unlocked_abilities.has(&"lightstep"), "Walking into the branch grants Lightstep")
	await capture("m2_crest")

	await cross_door(false)
	check(game.current_entry == &"East" and not game.current_room.has_node("SunKey"), "Passage reaches cleared Sanctum")
	await capture("m2_shortcut")
	await cross_door(true)
	check(game.current_entry == &"Start", "Reverse route returns to the west side of the Bridge")
	await walk_to(880, true, [265, 454])
	await settle()
	await capture("m2_above_guard")
	await walk_to(1520, true)
	await settle()
	check(player.is_on_floor() and absf(player.position.y - 160) < 1, "Walk on light above the pit")
	await capture("m2_high")
	await walk_to(2190, true)
	await capture("m2_descent")
	await cross_door(true)
	await cross_door(false)

	# The low road, local pit return and live guard still work below the span.
	await walk_to(1520, false)
	for tick in 60:
		await physics_frame
		if player.position.x > 2100:
			break
	check(player.position.distance_to(Vector2(2224, 480)) < 1 and player._health == 10, "Pit under the span returns locally")
	check(game.current_room.get_node("HighPath").active, "Local return preserves Lightstep")
	await walk_to(1050, false, [1648])
	for tick in 300:
		await physics_frame
		if player.is_dead():
			break
	check(player.is_dead(), "Guard must still be dangerous on the low road")
	for tick in 120:
		await physics_frame
		if not player.is_dead() and not game.transitioning:
			break
	check(game.current_id == &"sanctum" and game.current_entry == &"Beacon", "Recover at the lit beacon")
	check(player == game.player and player._health == player.max_health, "Revive the persistent player")
	check(not game.current_room.has_node("SunKey") and not game.current_room.get_node("Shortcut").locked, "Death keeps the passage open")
	await capture("m2_revisit")
	# Fixed-fps runs can simulate the whole revival inside the guard's real-time hitstop.
	var deadline := Time.get_ticks_msec() + 1000
	while Engine.time_scale < 1.0 and Time.get_ticks_msec() < deadline:
		await process_frame
	check(Engine.time_scale == 1.0, "Hitstop must expire before walking back")
	await cross_door(true, player.max_health)
	await walk_to(-270, false)
	check(not game.current_room.has_node("LightstepCrest"), "The traversal reward stays collected")
	check(game.current_room.get_node("HighPath").active and progress.collected_ids.size() == 2, "Both rewards persist")
	await capture("m2_cleared")

	var restart := InputEventAction.new()
	restart.action = "restart"
	restart.pressed = true
	root.push_input(restart)
	await scene_changed
	await settle()
	var bridge = current_scene.current_room
	check(not bridge.get_node("WestGate").opened and bridge.has_node("LightstepCrest"), "Fresh run restores the branch")
	check(current_scene.progress.unlocked_abilities.is_empty() and not bridge.get_node("HighPath").active, "R clears Lightstep")
	print("BACKTRACKING TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func settle() -> void:
	for i in 12:
		await physics_frame
