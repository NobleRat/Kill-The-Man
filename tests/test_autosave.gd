extends SceneTree

const Manager := preload("res://save/save_manager.gd")
const SaveData := preload("res://save/save_data.gd")
const RunProgress := preload("res://levels/run_progress.gd")

var failures := 0
var folder: String
var store: Manager
var game


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for tick in 10:
		await physics_frame


func launch(block_beacon := false) -> void:
	if is_instance_valid(game):
		game.free()
	game = load("res://levels/run.tscn").instantiate()
	check(game.use_player_save, "Launcher opts into persistent play")
	game.save_store = store
	if block_beacon:
		var room = game.rooms[&"sanctum"].instantiate()
		room.get_node("Entries/Beacon").position = Vector2(-100, 0)
		var edited := PackedScene.new()
		check(edited.pack(room) == OK, "Pack changed map")
		room.free()
		game.rooms[&"sanctum"] = edited
	root.add_child(game)
	current_scene = game
	await settle()


func touch(node: String) -> void:
	game.player.position = game.current_room.get_node(node).position
	await settle()


func contents(name := Manager.ACTIVE) -> String:
	return FileAccess.get_file_as_string(folder.path_join(name))


func fixture(text: String) -> void:
	var file := FileAccess.open(folder.path_join(Manager.ACTIVE), FileAccess.WRITE)
	check(file != null and file.store_string(text), "Write private save fixture")
	if file:
		file.close()


func status() -> String:
	var label = game.get_node_or_null("Feedback/SaveStatus")
	return label.text if label and label.is_visible_in_tree() else ""


func restart() -> void:
	var pressed := InputEventAction.new()
	pressed.action = "restart"
	pressed.pressed = true
	root.push_input(pressed)
	await scene_changed
	game = current_scene
	await settle()


func run() -> void:
	folder = "user://autosave_test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = Manager.new(folder)
	await save_route()
	await reopen_route()
	var good := contents()
	await test_placement(good)
	await test_content_change(good)
	await test_recovery()
	await test_failed_write()
	await test_restart()
	game.free()
	for name in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(name)) == OK, "Remove private fixture")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private folder")
	print("AUTOSAVE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func save_route() -> void:
	await launch()
	var saved := store.read_save()
	check(saved.error == OK and saved.data.progress.visited_rooms.has(&"bridge"), "Save first committed visit")
	check(not FileAccess.file_exists(folder.path_join(Manager.BACKUP)), "First landing writes once")
	game.travel(&"sanctum", &"West")
	await settle()
	saved = store.read_save()
	check(saved.data.progress.visited_rooms.size() == 2 and saved.data.checkpoint_entry == &"Start", "A door saves exploration but not a checkpoint")
	await touch("Checkpoint")
	check(store.read_save().data.checkpoint_entry == &"Beacon", "Beacon persists immediately")
	await touch("SunKey")
	check(store.read_save().data.progress.collected_ids.has(&"sun_key"), "Key persists immediately")
	game.travel(&"bridge", &"Start")
	await settle()
	game.player.position = Vector2(85, 480)
	Input.action_press("move_left")
	for tick in 25:
		await physics_frame
	Input.action_release("move_left")
	await settle()
	check(store.read_save().data.progress.opened_shortcuts.has(&"sun_passage"), "Gate persists immediately")
	await touch("LightstepCrest")
	saved = store.read_save()
	check(saved.data.progress.unlocked_abilities.has(&"lightstep") and saved.data.checkpoint_room == &"sanctum", "Ability and remote beacon persist together")


func reopen_route() -> void:
	var before := contents(Manager.BACKUP)
	await launch()
	check(game.current_id == &"sanctum" and game.current_entry == &"Beacon", "Reopen at the saved checkpoint rather than the last door")
	check(game.player._health == game.player.max_health and game.player.visible, "Reopen at full health")
	check(game.current_room.has_node("Checkpoint") and game.current_room.get_node("Checkpoint").active, "Restore beacon before first arrival")
	check(not game.current_room.has_node("SunKey") and not game.current_room.get_node("Shortcut").locked, "Reward and passage restored")
	game.travel(&"bridge", &"Start")
	await settle()
	check(game.current_room.get_node("WestGate").opened and game.current_room.get_node("HighPath").active, "Restore Bridge unlocks before entry")
	check(contents(Manager.BACKUP) == before, "Restoring and revisiting must not rotate a backup")


func test_placement(good: String) -> void:
	for pair in [["lost", "Beacon"], ["sanctum", "Removed"], ["sanctum", "East"], ["sanctum", "Beacon"]]:
		var obsolete: Dictionary = JSON.parse_string(good)
		obsolete.checkpoint_room = pair[0]
		obsolete.checkpoint_entry = pair[1]
		fixture(JSON.stringify(obsolete))
		var original := contents()
		await launch(pair[0] == "sanctum" and pair[1] == "Beacon")
		check(game.current_id == &"bridge" and game.checkpoint_entry == &"Start", "Fallback from %s" % [pair])
		check(game.player.visible and not game.transitioning and game.player.is_physics_processing(), "Fallback releases input")
		check(game.progress.unlocked_abilities.has(&"lightstep") and contents() == original, "Keep unlocks and preserve original on fallback")
		check("Checkpoint" in status(), "Explain placement fallback")


func test_content_change(good: String) -> void:
	var changed: Dictionary = JSON.parse_string(good)
	changed.visited_rooms.append("removed")
	changed.collected_ids = ["removed"]
	changed.defeated_encounters = ["removed"]
	changed.opened_shortcuts.append("removed")
	fixture(JSON.stringify(changed))
	var incompatible := contents()
	await launch()
	check(game.progress.visited_rooms.size() == 2 and game.progress.defeated_encounters.is_empty(), "Do not apply unknown room or encounter flags")
	check(game.progress.collected_ids.is_empty() and game.progress.opened_shortcuts.is_empty(), "Reject unknown rewards and gates without their key")
	check(game.progress.unlocked_abilities.is_empty() and game.current_room.get_node("Shortcut").locked, "An ability needs its granting pickup")
	check("read-only" in status(), "Explain incompatible progress")
	await touch("SunKey")
	check(contents() == incompatible, "Never overwrite unrecognized progression")


func test_recovery() -> void:
	# Seed a known backup just before the crest, independent of earlier tests.
	var progress := RunProgress.new()
	progress.visited_rooms[&"bridge"] = true
	progress.visited_rooms[&"sanctum"] = true
	progress.collect(&"sun_key")
	progress.opened_shortcuts[&"sun_passage"] = true
	var record := SaveData.snapshot(&"sanctum", &"Beacon", progress)
	fixture(JSON.stringify(record))
	var original := contents()
	check(store.write_save(record) == OK, "Prepare a recoverable beacon backup")
	fixture("{")
	await launch()
	check(game.current_room != null and "Recovered" in status() and contents() == "{", "Disclose backup recovery without rewriting active")
	check(game.travel(&"bridge", &"Start"), "Leave recovered beacon")
	await settle()
	check("Recovered" in status() and contents() == "{", "Revisiting a room does not repair the slot")
	await touch("LightstepCrest")
	var repaired := store.read_save()
	check(repaired.error == OK and repaired.source == Manager.ACTIVE and status().is_empty(), "First successful autosave clears recovery notice and restores active slot")
	check(contents(Manager.BACKUP) == original, "Damaged active must not displace recovered backup")
	await launch()
	check(game.current_id == &"sanctum" and game.current_entry == &"Beacon" and status().is_empty(), "Repaired slot reopens at beacon without recovery")
	check(game.progress.unlocked_abilities.has(&"lightstep") and not game.current_room.get_node("Shortcut").locked, "Repaired save retains both new and recovered progress")

	fixture('{"version":2}')
	await launch()
	check(game.current_room == null and "Save" in status() and "R" in status(), "Unsupported save offers a safe way out, not a replacement")
	check(contents() == '{"version":2}', "Unsupported version stays intact")
	check(not game.travel(&"bridge", &"Start"), "No gameplay transition can bypass a failed load")
	await restart()
	check(game.current_room != null and not game.save_store and contents() == '{"version":2}', "Practice escapes a blocked load without replacing the save")


func test_failed_write() -> void:
	fixture(JSON.stringify(SaveData.snapshot(&"bridge", &"Start", RunProgress.new())))
	await launch()
	var blocked := folder.path_join(Manager.STAGE)
	check(DirAccess.make_dir_absolute(blocked) == OK, "Block staging in isolated storage")
	var original := contents()
	game.travel(&"sanctum", &"West")
	await settle()
	await touch("Checkpoint")
	check("Save failed" in status() and contents() == original, "Report failed writes independently of reward notices")
	check(game.checkpoint_entry == &"Beacon" and game.player.is_physics_processing(), "Keep playing after save failure")
	check(DirAccess.remove_absolute(blocked) == OK, "Unblock staging")
	game.player.position = Vector2(920, 480)
	await settle()
	await touch("Checkpoint")
	check(store.read_save().data.checkpoint_entry == &"Beacon" and status().is_empty(), "Retouching a lit beacon retries dirty state and clears warning")


func test_restart() -> void:
	var prior := contents()
	await restart()
	check(game.current_id == &"bridge" and not game.save_store and "Practice" in status(), "R explicitly starts unsaved practice")
	game.travel(&"sanctum", &"West")
	await settle()
	await touch("SunKey")
	check(contents() == prior, "Practice must not replace the active save")
