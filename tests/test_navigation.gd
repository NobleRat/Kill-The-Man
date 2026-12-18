extends "res://tests/route_driver.gd"
## Exercise the map on the playable return route, including a key-only Continue.

const Manager := preload("res://save/save_manager.gd")
const SaveData := preload("res://save/save_data.gd")
var store: Manager
var folder: String
var chart


func settle() -> void:
	for tick in 12:
		await physics_frame


func launch() -> void:
	if current_scene:
		current_scene.free()
	game = load("res://levels/run.tscn").instantiate()
	game.save_store = store
	root.add_child(game)
	current_scene = game
	player = game.player
	chart = game.get_node("Map/Chart")
	await settle()


func toggle() -> void:
	var key := InputEventAction.new()
	key.action = &"map"
	key.pressed = true
	root.push_input(key)


func read_map(label: String):
	var record := SaveData.snapshot(game.checkpoint_room, game.checkpoint_entry, game.progress)
	var hashes := {}
	for file in DirAccess.get_files_at(folder):
		hashes[file] = FileAccess.get_sha256(folder.path_join(file))
	toggle()
	check(paused and chart.visible, "Pause at " + label)
	var view = chart.get("local_map")
	check(view != null, "Map needs a local view of the committed room")
	if view:
		var drawing = chart.LocalChart.new(chart, view)
		var pin: Vector2 = drawing.project(view.feet)
		check(view.feet.is_equal_approx(game.current_room.to_local(player.global_position))
			and drawing.FIELD.has_point(pin), "Project actual feet inside the chart at " + label)
		var font := ThemeDB.fallback_font
		check(font.get_string_size(view.heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x < 180
			and font.get_string_size(view.hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x < 770,
			"Guide fits its strip at " + label)
		for door in view.doors:
			var at: Vector2 = drawing.project(door.at)
			check(drawing.FIELD.has_point(at) and signf(at.x - pin.x) == signf(door.at.x - view.feet.x),
				"Keep each exit on its physical side at " + label)
	await capture("map_" + label)
	toggle()
	await settle()
	check(not paused and not chart.visible, "Resume at " + label)
	check(SaveData.snapshot(game.checkpoint_room, game.checkpoint_entry, game.progress) == record,
		"Opening the map must not change progress at " + label)
	check(DirAccess.get_files_at(folder).size() == hashes.size(), "No extra save files")
	for file in hashes:
		check(FileAccess.get_sha256(folder.path_join(file)) == hashes[file], "Map leaves " + file + " unchanged")
	return view


func run() -> void:
	folder = "user://navigation_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = Manager.new(folder)
	await launch()
	var view = await read_map("start")
	if view:
		await check_bridge(view)
		await check_key_return()
		await check_branches()
		await check_detours()
	current_scene.free()
	for file in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(file)) == OK, "Remove navigation fixture")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private directory")
	print("NAVIGATION TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func check_bridge(view) -> void:
	check(view.feet.is_equal_approx(player.position) and view.facing == 1, "Initial feet and facing")
	check(view.arrival == Vector2(240, 480) and view.checkpoint == view.arrival, "Start is a real map checkpoint")
	check(view.points[&"sun_passage"] == Vector2(-16, 480) and view.gate_top == 256
		and view.points.has(&"lightstep_crest"),
		"Visible west gate and crest match the room")
	check(view.ledges == [Rect2(576, 320, 608, 10)] and view.pits == [Vector2(1440, 1600)],
		"Preserve the bypass and the real gap")
	check(view.lights.size() == 3 and not view.lightstep, "Mark dormant spans as unavailable")
	check(view.doors.size() == 2 and view.doors.all(func(door): return door.to_id == &""),
		"Neither exit can name an unexplored destination")
	check(view.doors[0].at == Vector2(-480, 480) and view.doors[0].locked and view.doors[0].direction == -1
		and view.doors[1].at == Vector2(2400, 480) and not view.doors[1].locked
		and view.doors[1].sign == "EAST ARCH", "Physical exit order, sign and states")
	check("Sun Key" in view.hint and "Sanctum" not in view.hint, "Explain the lock without spoiling the next room")
	await walk_to(130, false)
	await settle()
	view = await read_map("left")
	check(view.facing == -1 and is_zero_approx(player.velocity.x) and view.feet.is_equal_approx(player.position),
		"Idle facing cannot be inferred from speed")
	player.get_node("Visual/Sword").turn_requested.emit(1.0)
	view = await read_map("turn")
	check(view.facing == 1 and is_zero_approx(player.velocity.x), "Capture the sword's turn without movement")
	await walk_to(2180, true, [500, 1392])
	await cross_door(true, player.max_health)
	await settle()


func check_key_return() -> void:
	var view = await read_map("junction")
	check(view.arrival == Vector2(272, 480) and view.checkpoint == Vector2.INF,
		"Distinguish arrival from the checkpoint in another room")
	check(view.doors.size() == 4 and view.doors[0].to_id == &"bridge" and view.doors[0].at == Vector2(96, 480)
		and view.doors[0].sign == "WEST ARCH"
		and view.doors[1].sign == "ASCENT" and view.doors[1].at == Vector2(320, 160)
		and view.doors[2].manual and view.doors[2].at == Vector2(784, 480)
		and view.doors[3].locked, "Read both elevations, the E arch and the reverse seal")
	check(view.doors[1].to_id == &"" and view.doors[2].to_id == &"" and view.doors[2].sign.is_empty(),
		"Map signs must not name undiscovered rooms")
	check(view.ledges.size() == 2 and view.points[&"sun_key"] == Vector2(1584, 480), "Gallery and pickup")
	await walk_to(1170, true, [845])
	await settle()
	await walk_to(1570, true)
	await settle()
	view = await read_map("key")
	check(view.has_key and not view.passage_open and view.next_room == &"bridge" and not view.points.has(&"sun_key")
		and view.doors[3].locked and view.target == view.doors[0].at, "Highlight the open west arch, never the sealed east one")
	check("Bridge" in view.hint and "west gate" in view.hint and "left" in view.hint, "Give a usable return direction")
	await launch()
	view = await read_map("continue")
	check(view.has_key and not view.passage_open and view.target == Vector2(96, 480)
		and view.checkpoint == Vector2(1200, 416), "Continue restores key-only guidance and beacon")
	await walk_to(310, false)
	await cross_door(false, player.max_health)
	await settle()
	view = await read_map("return")
	check(view.target == Vector2(-16, 480) and view.arrival == Vector2(2224, 480)
		and view.doors[0].locked and view.has_key, "Direct the player across the Bridge to the actual gate")
	await walk_to(164, false, [1648, 1258])
	await settle()
	await walk_to(-110, false)
	await settle()
	view = await read_map("opened")
	check(view.passage_open and not view.doors[0].locked and not view.lightstep
		and view.target == Vector2.INF and view.next_room.is_empty(),
		"Gate contact clears the route hint without granting the crest")
	await walk_to(-210, false)
	await settle()
	await walk_to(880, true, [265, 454])
	await settle()
	await walk_to(1520, true)
	await settle()
	view = await read_map("span")
	check(view.lightstep and not view.points.has(&"lightstep_crest") and absf(view.feet.y - 160) < 1
		and view.lights.has(Rect2(416, 160, 1600, 10)) and view.pits.size() == 1,
		"Show a real rider on the active crossing and preserve the pit")


func check_branches() -> void:
	check(game.travel(&"belfry", &"Crown"), "Visit tower")
	await settle()
	var view = await read_map("tower")
	check(view.ledges.size() == 7 and view.points[&"great_bell"] == Vector2(610, -870)
		and view.checkpoint == Vector2(960, -640) and view.doors[0].at == Vector2(144, 480),
		"Show the complete climb, Great Bell, summit and return door")
	check(game.travel(&"village", &"Market"), "Visit Market")
	await settle()
	view = await read_map("market")
	check(not view.claimed and view.checkpoint == Vector2(2368, 480) and view.points[&"watchyard"].x == 3780
		and view.ledges == [Rect2(672, 320, 896, 10)], "Market, Watchyard and actual shop roof")
	var record := SaveData.snapshot(game.checkpoint_room, game.checkpoint_entry, game.progress)
	record.defeated_encounters = ["captain_vesper"]
	if store.write_save(record) != OK:
		check(false, "Write a private cleared Watchyard fixture")
		return
	await launch()
	view = await read_map("claimed")
	check(view.claimed and view.checkpoint == Vector2(2368, 480), "Map reflects the restored banner at Market")
	check(game.travel(&"sanctum", &"Street"), "Return to the junction")
	await settle()
	view = await read_map("known")
	check(view.doors[1].to_id == &"belfry" and view.doors[2].sign == "VILLAGE"
		and view.doors[2].manual and not view.doors[3].locked, "Reveal signs only after visits, retain E")
	player.position = Vector2(784, 480)
	view = await read_map("manual")
	check(view.feet == view.doors[2].at, "Locate the player inside the E arch")


func check_detours() -> void:
	# An alternate start has a real key, but no knowledge of the Bridge yet.
	current_scene.free()
	game = load("res://levels/game.tscn").instantiate()
	game.start_room = &"sanctum"
	game.start_entry = &"Beacon"
	root.add_child(game)
	current_scene = game
	player = game.player
	chart = game.get_node("Map/Chart")
	await settle()
	await walk_to(1570, true)
	await settle()
	var view = await read_map("unknown_gate")
	check(view.has_key and view.target == Vector2.INF and view.next_room.is_empty() and "Bridge" not in view.hint
		and view.doors.all(func(door): return door.to_id == &""), "No route through an undiscovered room")
	check(game.travel(&"bridge", &"East"), "Discover Bridge")
	await settle()
	# Alter this disposable instance only. A static picture would still show the old edge.
	var tiles: TileMapLayer = game.current_room.get_node("Tiles")
	tiles.erase_cell(Vector2i(18, 10))
	view = await read_map("edited")
	check(view.ledges == [Rect2(608, 320, 576, 10)], "Trace the live tiles when opening the map")
	player.position = Vector2(1520, 698)
	view = await read_map("fall")
	check(view.feet.y > view.ground_y and view.feet.x > view.pits[0].x
		and view.feet.x < view.pits[0].y, "Follow a fall into the gap before pit recovery")
	check(player.position.distance_to(view.arrival) < 1.0, "Map preserves the local pit return")
	check(game.travel(&"belfry", &"Crown"), "Detour to the tower with the key")
	await settle()
	view = await read_map("tower_key")
	check(view.target == Vector2(144, 480) and view.next_room == &"sanctum" and "Sanctum" in view.hint
		and "Drop right" in view.hint and "west gate" in view.hint, "Crown guidance points down to the Sanctum arch")
	await walk_to(1170, true)
	for tick in 120:
		await physics_frame
		if player.is_on_floor() and absf(player.position.y - 480) < 1:
			break
	await cross_door(false, player.max_health)
	await settle()
	view = await read_map("gallery")
	check(game.current_entry == &"Gallery" and view.target == Vector2(96, 480)
		and "Drop right" in view.hint, "Do not send the player left through Ascent again")
	await walk_to(768, true)
	await settle()
	await settle()
	await cross_door(false, player.max_health)
	await settle()
	check(game.current_id == &"bridge" and game.current_entry == &"East", "Drop right, then leave via the West Arch")
	check(game.travel(&"village", &"Market"), "Detour to Market with the key")
	await settle()
	view = await read_map("market_key")
	check(view.target == Vector2(112, 480) and view.next_room == &"sanctum" and "Sanctum" in view.hint
		and "west gate" in view.hint, "Market guidance points back through the Sanctum")
	check(player.take_hit(player.max_health, Vector2.ZERO), "Fixture must enter the death animation")
	toggle()
	check(not paused and not chart.visible, "Do not open the map during death")
