extends "res://tests/route_driver.gd"

const Manager := preload("res://save/save_manager.gd")
const SaveData := preload("res://save/save_data.gd")
const Progress := preload("res://levels/run_progress.gd")
var store: Manager


func settle() -> void:
	for i in 20:
		await physics_frame


func launch() -> bool:
	if current_scene:
		current_scene.free()
	var menu = load("res://ui/main_menu.tscn").instantiate()
	menu.save_store = store
	root.add_child(menu)
	current_scene = menu
	await settle()
	if not menu.resume.has_focus():
		check(false, "Continue must be available")
		return false
	menu.resume.pressed.emit()
	for tick in 60:
		await process_frame
		if current_scene and current_scene.get("player"):
			game = current_scene
			player = game.player
			await settle()
			return true
	check(false, "Continue must enter gameplay")
	return false


func run() -> void:
	var folder := "user://belfry_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = Manager.new(folder)
	var old := Progress.new()
	old.visited_rooms[&"bridge"] = true
	old.visited_rooms[&"sanctum"] = true
	old.collect(&"sun_key")
	old.open_shortcut(&"sun_passage", &"sun_key")
	check(store.write_save(SaveData.snapshot(&"sanctum", &"Beacon", old)) == OK, "Seed prior two-room save")
	if await launch():
		check(game.current_entry == &"Beacon" and not game.progress.visited_rooms.has(&"belfry"), "Old saves gain no free discovery")
		check(game.rooms.has(&"belfry") and game.current_room.has_node("BelfryDoor"), "Sanctum needs a connected Belfry")
		if game.rooms.has(&"belfry") and game.current_id == &"sanctum":
			await enter_tower()
	if current_scene:
		current_scene.free()
	for file in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(file)) == OK, "Remove private fixture")
	check(DirAccess.remove_absolute(folder) == OK, "Remove private directory")
	print("BELFRY TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func step_to(x: float, y: float) -> void:
	var right: bool = player.position.x < x
	await walk_to(x - (15 if right else -15), right, [player.position.x])
	await settle()
	check(player.is_on_floor() and absf(player.position.y - y) < 1, "Expected landing at %s, got %s" % [Vector2(x, y), player.position])


func enter_tower() -> void:
	await walk_to(730, false)
	await settle()
	await capture("tower_stairs")
	check(game.current_room.get_node("BelfryDoor").sign == "ASCENT", "Mark the optional upper arch")
	await step_to(608, 320)
	await step_to(480, 160)
	await cross_door(false, player.max_health)
	await settle()
	check(game.current_id == &"belfry" and game.current_entry == &"Base", "Reach the tower via Sanctum ledges")
	var saved := store.read_save()
	check(saved.error == OK and saved.data.progress.visited_rooms.has(&"belfry") and saved.data.checkpoint_entry == &"Beacon", "First visit saves discovery without moving the checkpoint")
	await capture("tower_base")
	if game.current_id != &"belfry":
		return
	var base_y: float = player.position.y
	var base_view: float = game.camera.get_screen_center_position().y
	var y := base_y
	for x in [512, 640, 768, 640, 512, 640, 768]:
		y -= 160
		await step_to(x, y)
		if not player.is_on_floor() or absf(player.position.y - y) > 1:
			return
		check(root.get_visible_rect().has_point(root.canvas_transform * player.position), "Landing stays visible")
		if x == 640 and y == -160:
			await capture("tower_mid")
	check(base_view - game.camera.get_screen_center_position().y > 800, "Camera follows the climb")
	check(game.current_room.has_node("GreatBell") and game.current_room.get_node("GreatBell").is_visible_in_tree(), "Summit needs a visible landmark")
	await walk_to(952, true)
	await settle()
	check(game.checkpoint_room == &"belfry" and game.checkpoint_entry == &"Crown", "Light the summit checkpoint")
	await capture("tower_crown")
	if game.checkpoint_room != &"belfry":
		return
	if not await launch():
		return
	check(game.current_id == &"belfry" and game.current_entry == &"Crown" and player.is_on_floor(), "Reopen at summit on safe ground")
	check(game.progress.opened_shortcuts.has(&"sun_passage") and game.progress.visited_rooms.size() == 3, "Preserve the older route and new visit")
	var chart = game.get_node("Map/Chart")
	var toggle := InputEventAction.new()
	toggle.action = "map"
	toggle.pressed = true
	root.push_input(toggle)
	check(paused and chart.here == &"belfry" and chart.checkpoint_label == "Belfry  /  Crown", "Summit map after Continue")
	check(chart.routes.size() == 3 and chart.routes.any(func(path): return path.from_id == &"sanctum" and path.to_id == &"belfry"), "Tower has one revealed link to Sanctum")
	await capture("tower_map")
	root.push_input(toggle)
	await settle()
	await walk_to(1170, true)
	for tick in 120:
		await physics_frame
		if player.is_on_floor() and absf(player.position.y - base_y) < 1:
			break
	check(player.is_on_floor() and absf(player.position.y - base_y) < 1, "Drop down clear of the steps")
	await walk_to(350, false)
	await cross_door(false, player.max_health)
	await settle()
	check(game.current_id == &"sanctum" and game.current_entry == &"Gallery" and player.is_on_floor(), "Return to safe Sanctum gallery")
	check(game.checkpoint_entry == &"Crown" and not game.current_room.has_node("SunKey"), "Return preserves checkpoint and earlier rewards")
	await capture("tower_return")
	player.take_hit(player.max_health, Vector2.ZERO, 0.0)
	await create_timer(player.death_restart_delay + 0.15, true, false, true).timeout
	await settle()
	check(game.current_id == &"belfry" and game.current_entry == &"Crown" and player._health == player.max_health, "Death in Sanctum revives at the Crown")