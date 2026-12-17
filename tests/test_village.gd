extends "res://tests/route_driver.gd"

const Manager := preload("res://save/save_manager.gd")
var store: Manager


func settle() -> void:
	for tick in 15:
		await physics_frame


func tap(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)


func launch() -> void:
	if current_scene:
		current_scene.free()
	game = load("res://levels/run.tscn").instantiate()
	game.save_store = store
	root.add_child(game)
	current_scene = game
	player = game.player
	await settle()


func run() -> void:
	var folder := "user://village_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = Manager.new(folder)
	await launch()
	await walk_to(2180, true, [500, 1392])
	await cross_door(true, player.max_health)
	await settle()
	tap(KEY_E)
	await walk_to(848, true)
	await settle()
	check(game.current_id == &"sanctum", "The village arch must not intercept through traffic")
	await walk_to(800, false)
	await settle()
	await capture("village_sign")
	tap(KEY_M)
	check(paused, "Map opens at the village arch")
	tap(KEY_E)
	tap(KEY_M)
	await settle()
	check(game.current_id == &"sanctum", "The map must consume interact input")
	tap(KEY_E)
	await settle()
	check(game.current_id == &"village" and game.current_entry == &"West", "E at the street arch must enter Village")
	if game.current_id == &"village":
		await street()
	current_scene.free()
	for file in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(file)) == OK, "Remove private fixture")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private folder")
	print("VILLAGE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func street() -> void:
	check(player.is_on_floor() and game.checkpoint_entry == &"Start", "Arrive on foot without replacing checkpoint")
	var saved := store.read_save()
	check(saved.error == OK and saved.data.progress.visited_rooms.has(&"village")
		and saved.data.checkpoint_entry == &"Start", "Save the visit before lighting Market")
	await capture("village_west")
	await walk_to(984, true)
	var guard = game.current_room.get_node("Guard")
	check(guard._state != guard.State.PATROL, "The street route must alert the guard")
	await capture("village_street")
	await walk_to(2368, true)
	await settle()
	check(game.checkpoint_room == &"village" and game.checkpoint_entry == &"Market", "Light the market on foot")
	check(game.current_room.has_node("MarketSquare") and game.current_room.get_node("MarketSquare").is_visible_in_tree(),
		"The market needs a visible landmark")
	await capture("village_market")
	await launch()
	check(game.current_id == &"village" and game.current_entry == &"Market" and player.is_on_floor(), "Resume at Market")
	if game.current_id != &"village":
		return
	tap(KEY_M)
	var chart = game.get_node("Map/Chart")
	check(paused and chart.here == &"village" and chart.checkpoint_label == "Village  /  Market", "Market map on resume")
	check(chart.routes.any(func(path): return path.from_id == &"sanctum" and path.to_id == &"village"), "Discover the road")
	check(not chart.discovered.has(&"belfry"), "Hide the unvisited tower")
	await capture("village_map")
	tap(KEY_M)
	await settle()
	await walk_to(316, false)
	await cross_door(false, player._health)
	await settle()
	check(game.current_id == &"sanctum" and game.current_entry == &"Street" and player.is_on_floor(), "Walk back to Sanctum")
	check(not game.progress.visited_rooms.has(&"belfry") and game.progress.opened_shortcuts.is_empty(), "No ascent or shortcut required")
	await bypass()


func bypass() -> void:
	await walk_to(770, true)
	await settle()
	tap(KEY_E)
	await settle()
	check(game.current_id == &"village", "Return to village without the shortcut")
	if game.current_id != &"village":
		return
	await walk_to(1080, true, [604])
	await settle()
	check(player.is_on_floor() and absf(player.position.y - 320) < 1, "One jump must reach the roof")
	var guard = game.current_room.get_node("Guard")
	check(guard._state == guard.State.PATROL,
		"Rooftop should avoid alerting the street guard")
	await capture("village_roof")
	await walk_to(1856, true)
	await settle()
	check(player.is_on_floor() and absf(player.position.y - 480) < 1 and player._health == player.max_health,
		"Bypass rejoins the street before the market without damage")
