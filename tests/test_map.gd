extends SceneTree

const Manager := preload("res://save/save_manager.gd")
const RunProgress := preload("res://levels/run_progress.gd")
const SaveData := preload("res://save/save_data.gd")

var failures := 0
var game
var overlay


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10:
		await physics_frame


func tap(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event)


func run() -> void:
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	await settle()
	overlay = game.get_node("Map/Chart")
	var hint: Label = game.get_node_or_null("Map/Hint")
	check(hint != null and hint.is_visible_in_tree(), "Show a controls hint in gameplay")
	tap(KEY_M)
	await settle()
	check(hint != null and not hint.is_visible_in_tree(), "Hide controls hint under map")
	check(paused and overlay != null and overlay.is_visible_in_tree(), "M opens the map and pauses the world")
	if paused and overlay:
		await test_pause()
		await test_discovery()
		await test_resume()
	print("MAP TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func test_pause() -> void:
	var player = game.player
	var guard = game.current_room.get_node("Guard")
	var feet: Vector2 = player.position
	var enemy: Vector2 = guard.position
	tap(KEY_R)
	tap(KEY_SPACE)
	await settle()
	check(current_scene == game and paused and not player.can_process() and not guard.can_process(), "No restart or simulation under map")
	check(player.position == feet and guard.position == enemy, "Actors freeze")
	check(not game.travel(&"sanctum", &"West"), "Reject travel while paused")
	for action in [&"move_right", &"jump", &"dash", &"attack"]:
		Input.action_press(action)
	tap(KEY_ESCAPE)
	await settle()
	check(not paused and not overlay.visible, "Escape resumes")
	check(player.position.is_equal_approx(feet) and not player._sword.is_busy(), "Held inputs and same-frame clicks do not leak on resume")
	for action in [&"move_right", &"jump", &"dash", &"attack"]:
		Input.action_release(action)
	Input.action_press("move_right")
	await settle()
	Input.action_release("move_right")
	check(player.position.x > feet.x, "Fresh input works immediately after resume")
	tap(KEY_ESCAPE)
	check(paused and overlay.visible, "Escape also opens the pause map")
	tap(KEY_M)
	await settle()
	check(not paused, "M closes the pause map")
	await settle()
	feet = player.position
	tap(KEY_M)
	physical_input(true)
	check(Input.is_action_pressed("attack") and Input.is_action_pressed("jump"), "Fixture exercises mouse and keyboard polling")
	tap(KEY_M)
	await settle()
	check(not paused and player.position.is_equal_approx(feet) and not player._sword.is_busy(), "Mouse and jump pressed on the map cannot fire on resume")
	physical_input(false)


func physical_input(down: bool) -> void:
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	jump.pressed = down
	Input.parse_input_event(jump)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	Input.parse_input_event(click)
	Input.flush_buffered_events()


func route_from(room: StringName, gate: StringName = &"") -> Dictionary:
	for route in overlay.routes:
		if route.from_id == room and route.gate == gate:
			return route
	check(false, "Missing route from %s via %s" % [room, gate])
	return {"to_id": &"missing", "locked": true}


func test_discovery() -> void:
	tap(KEY_M)
	check(overlay.discovered == [&"bridge"], "Only the committed Bridge is named")
	check(overlay.checkpoint_label == "Bridge  /  Start", "Show readable checkpoint on map")
	await capture("first")
	check(overlay.here == &"bridge" and overlay.checkpoint == &"bridge" and overlay.entry == &"Start", "Start is the first checkpoint")
	check(overlay.routes.size() == 2 and route_from(&"bridge").locked == false and route_from(&"bridge", &"sun_passage").locked, "Separate the open road from the locked shortcut")
	check(route_from(&"bridge").to_id == &"" and route_from(&"bridge", &"sun_passage").to_id == &"", "Do not reveal an unseen destination")
	tap(KEY_M)
	await settle()
	check(game.travel(&"sanctum", &"West"), "Take the open road")
	tap(KEY_M)
	check(not paused, "Cannot pause a pending transfer")
	await settle()
	tap(KEY_M)
	check(overlay.discovered == [&"bridge", &"sanctum"] and overlay.here == &"sanctum" and overlay.checkpoint == &"bridge", "New room and previous checkpoint are distinct")
	check(overlay.routes.size() == 4 and route_from(&"bridge").to_id == &"sanctum", "Merge reverse exits without merging parallel paths")
	var branches = overlay.routes.filter(func(path): return path.from_id == &"sanctum")
	check(branches.size() == 2 and branches.all(func(path): return path.to_id == &""), "Hide both new destinations")
	check(overlay.positions.has(&"village") and overlay.positions[&"village"].x > overlay.positions[&"sanctum"].x,
		"Show a road east of Sanctum")
	check(overlay.positions.size() == 4 and overlay.positions[&"belfry"].y < overlay.positions[&"sanctum"].y, "Belfry appears above Sanctum")
	await capture("sealed")
	tap(KEY_ESCAPE)
	await settle()
	game.player.position = game.current_room.get_node("Checkpoint").position
	await settle()
	game.player.position = game.current_room.get_node("SunKey").position
	await settle()
	game.travel(&"bridge", &"Start")
	await settle()
	tap(KEY_M)
	check(overlay.entry == &"Beacon" and overlay.checkpoint == &"sanctum" and route_from(&"bridge", &"sun_passage").locked, "Key alone does not open the passage")
	tap(KEY_M)
	await settle()
	game.player.position = Vector2(85, 480)
	Input.action_press("move_left")
	for i in 25:
		await physics_frame
	Input.action_release("move_left")
	await settle()
	tap(KEY_M)
	check(not route_from(&"bridge", &"sun_passage").locked and overlay.here == &"bridge", "Reflect gate contact without another room change")
	await capture("open")
	game.free()
	check(not paused, "Removing the map releases its pause")

func test_resume() -> void:
	var folder := "user://map_test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		check(false, "Create private slot")
		return
	var manager := Manager.new(folder)
	var state := RunProgress.new()
	state.visited_rooms[&"bridge"] = true
	state.visited_rooms[&"sanctum"] = true
	state.collect(&"sun_key")
	state.open_shortcut(&"sun_passage", &"sun_key")
	var record := SaveData.snapshot(&"sanctum", &"Beacon", state)
	check(manager.write_save(record) == OK, "Write private map fixture")
	game = load("res://levels/run.tscn").instantiate()
	game.save_store = manager
	root.add_child(game)
	current_scene = game
	await settle()
	overlay = game.get_node("Map/Chart")
	tap(KEY_M)
	check(overlay.here == &"sanctum" and overlay.discovered.size() == 2 and not route_from(&"bridge", &"sun_passage").locked, "Resume reads discovered rooms and gate from save")
	check(overlay.checkpoint_label == "Sanctum  /  Beacon", "Resumed checkpoint label")
	check(DirAccess.get_files_at(folder).size() == 1, "Map does not rotate the save")
	await capture("resumed")
	# Alternate starts can have three unexplored neighbors at the same time.
	game.progress.visited_rooms.erase(&"bridge")
	tap(KEY_M)
	await settle()
	tap(KEY_M)
	check(overlay.discovered == [&"sanctum"] and overlay.routes.all(func(path): return path.to_id == &""), "Unvisited neighbors remain anonymous")
	check(overlay.positions.size() == 4 and overlay.positions[&"bridge"] != overlay.positions[&"belfry"], "Show all three unexplored neighbors despite shared shortcut")
	await capture("neighbors")
	game.free()
	for file in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(file)) == OK, "Remove fixture")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private folder")


func capture(label: String) -> void:
	if "--capture-map" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://.godot/map_%s.png" % label) == OK, "Capture map")