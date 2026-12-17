extends SceneTree

const Manager := preload("res://save/save_manager.gd")
const SaveData := preload("res://save/save_data.gd")
const RunProgress := preload("res://levels/run_progress.gd")
const MENU := "res://ui/main_menu.tscn"

var failures := 0
var folder: String
var store: Manager
var menu


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("run")


func settle() -> void:
	for i in 10:
		await physics_frame


func show_menu() -> void:
	if current_scene:
		current_scene.free()
	menu = load(MENU).instantiate()
	menu.save_store = store
	root.add_child(menu)
	current_scene = menu
	await settle()


func action(key: StringName) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = down
		root.push_input(event)
		await process_frame
	await settle()


func fixture(text: String) -> void:
	var file := FileAccess.open(folder.path_join(Manager.ACTIVE), FileAccess.WRITE)
	check(file != null and file.store_string(text), "Write private fixture")
	if file:
		file.close()


func run() -> void:
	folder = "user://menu_test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = Manager.new(folder)
	check(ProjectSettings.get_setting("application/run/main_scene") == MENU, "F5 should open the title menu")
	await test_empty_slot()
	await test_continue()
	await test_confirm()
	await test_recovery()
	await test_changed_active()
	await test_protected_slots()
	current_scene.free()
	for name in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(name)) == OK, "Remove private file")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private folder")
	print("MAIN MENU TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func test_empty_slot() -> void:
	await show_menu()
	check(menu.start.size.y >= 40 and menu.start.get_global_rect().position.x > 0, "Menu buttons are inset and large enough for mouse use")
	check(menu.resume.disabled and menu.start.has_focus(), "Empty slot focuses New Game, not Continue")
	check(store.read_save().error == ERR_FILE_NOT_FOUND, "Opening the menu never starts a save")
	await action(&"ui_accept")
	check(current_scene.get("current_id") == &"bridge" and store.read_save().error == OK, "Enter starts a new persistent game")


func test_continue() -> void:
	var progress := RunProgress.new()
	progress.visited_rooms[&"bridge"] = true
	progress.visited_rooms[&"sanctum"] = true
	progress.collect(&"sun_key")
	check(store.write_save(SaveData.snapshot(&"sanctum", &"Beacon", progress)) == OK, "Prepare a beacon save")
	await show_menu()
	check(menu.resume.has_focus() and "Sanctum" in menu.status.text, "Show and focus the saved checkpoint")
	await action(&"ui_accept")
	check(current_scene.get("current_entry") == &"Beacon" and current_scene.progress.collected_ids.has(&"sun_key"), "Continue restores the actual run")


func click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)
	await settle()


func test_confirm() -> void:
	await show_menu()
	var original := FileAccess.get_file_as_bytes(folder.path_join(Manager.ACTIVE))
	await click(menu.start)
	check(root.gui_get_focus_owner().name == "Cancel", "Safe default on overwrite prompt")
	await action(&"ui_cancel")
	check(current_scene == menu and menu.start.is_visible_in_tree(), "Escape returns to choices")
	check(original == FileAccess.get_file_as_bytes(folder.path_join(Manager.ACTIVE)), "Cancel preserves every byte")
	await click(menu.start)
	await action(&"ui_down")
	await action(&"ui_accept")
	check(current_scene.get("current_id") == &"bridge" and current_scene.progress.collected_ids.is_empty(), "Confirmed New Game starts fresh")
	check(store.read_save().data.checkpoint_entry == &"Start" and original == FileAccess.get_file_as_bytes(folder.path_join(Manager.BACKUP)), "First committed arrival retains old run as backup")


func test_recovery() -> void:
	fixture("{")
	await show_menu()
	check(not menu.resume.disabled and "backup" in menu.status.text.to_lower(), "Explain recovery before loading")
	await action(&"ui_accept")
	check(current_scene.get("current_entry") == &"Beacon", "Continue uses backup")
	await show_menu()
	await click(menu.start)
	var changed := JSON.stringify(SaveData.snapshot(&"bridge", &"Start", RunProgress.new()))
	fixture(changed)
	await action(&"ui_down")
	await action(&"ui_accept")
	check(current_scene == menu and FileAccess.get_file_as_string(folder.path_join(Manager.ACTIVE)) == changed, "Do not confirm a different save")
	await show_menu()
	await click(menu.start)
	fixture('{"version":99}')
	await action(&"ui_down")
	await action(&"ui_accept")
	check(current_scene == menu and menu.resume.disabled and "unsupported" in menu.status.text.to_lower(), "Do not overwrite an unsupported save that appeared during confirmation")
	check(menu.start.text == "Practice", "An unreadable slot offers practice only")
	await action(&"ui_accept")
	check(current_scene.get("current_id") == &"bridge" and not current_scene.save_store, "Practice never opens player storage")
	check(FileAccess.get_file_as_string(folder.path_join(Manager.ACTIVE)) == '{"version":99}', "Unsupported file unchanged")


func test_changed_active() -> void:
	var progress := RunProgress.new()
	progress.visited_rooms[&"bridge"] = true
	progress.visited_rooms[&"sanctum"] = true
	fixture(JSON.stringify(SaveData.snapshot(&"sanctum", &"Beacon", progress)))
	await show_menu()
	await click(menu.start)
	check(root.gui_get_focus_owner().name == "Cancel", "Open confirmation for the original active save")
	# Same file and same checkpoint, but a different reward set.
	progress.collect(&"sun_key")
	var changed := JSON.stringify(SaveData.snapshot(&"sanctum", &"Beacon", progress))
	fixture(changed)
	await action(&"ui_down")
	await action(&"ui_accept")
	check(current_scene == menu and menu.resume.has_focus() and "changed" in menu.status.text, "Changed active progress requires a new decision")
	check(FileAccess.get_file_as_string(folder.path_join(Manager.ACTIVE)) == changed, "Stale confirmation cannot replace the new reward")


func test_protected_slots() -> void:
	# No usable fallback: Practice must be available even with a truncated active file.
	var backup := folder.path_join(Manager.BACKUP)
	if FileAccess.file_exists(backup):
		check(DirAccess.remove_absolute(backup) == OK, "Remove private fallback")
	for text in ['{"version":0}', '{"version":2}', '{"version":1,']:
		fixture(text)
		await show_menu()
		check(menu.resume.disabled and menu.start.has_focus() and menu.start.text == "Practice", "Protected slot offers Practice: " + text)
		await action(&"ui_accept")
		check(current_scene.get("current_id") == &"bridge" and not current_scene.save_store, "Practice remains playable without a writer")
		check(FileAccess.get_file_as_string(folder.path_join(Manager.ACTIVE)) == text, "Keep protected bytes: " + text)
