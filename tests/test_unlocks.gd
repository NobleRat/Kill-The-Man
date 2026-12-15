extends SceneTree

var failures := 0
var game
var player


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func touch(node_name: String) -> void:
	player.position = game.current_room.get_node(node_name).position
	await ticks(8)


func die_at_beacon() -> void:
	check(player.take_hit(999, Vector2.ZERO), "Lethal damage must land")
	for i in 90:
		await physics_frame
		if not player.is_dead() and not game.transitioning:
			break
	check(game.current_id == &"sanctum" and game.current_entry == &"Beacon", "Death rebuilds the checkpoint")
	check(game.player == player and player._health == player.max_health, "Revive the same player")


func run() -> void:
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	player = game.player
	player.death_restart_delay = 0.1
	var progress = game.progress
	var notice = game.get_node("Feedback/Notice")
	await ticks(6)
	check(not progress.open_shortcut(&"sun_passage", &"sun_key"), "A missing item cannot open a shortcut")
	Input.action_press("move_left")
	Input.action_press("dash")
	await ticks(40)
	Input.action_release("dash")
	Input.action_release("move_left")
	check(player.position.x >= 20 and player.position.x <= 22, "A dash must stop at the bars")
	check("SUN KEY NEEDED" in notice.text and "Sanctum" in notice.text, "Blocked player gets directions")
	check(game.current_room.get_node("Shortcut").locked, "Bridge arch starts sealed")

	game.travel(&"sanctum", &"West")
	await ticks(6)
	await touch("Shortcut")
	check(game.current_id == &"sanctum" and "SHORTCUT SEALED" in notice.text, "Cannot use the reverse arch early")
	await touch("Checkpoint")
	# The dead player's fall must not collect an item while waiting to revive.
	player.position = game.current_room.get_node("SunKey").position
	await die_at_beacon()
	check(progress.collected_ids.is_empty(), "Dead players cannot collect")
	var item = game.current_room.get_node("SunKey")
	item.body_entered.emit(game.current_room)
	check(progress.collected_ids.is_empty(), "Only the persistent player can collect")
	await touch("SunKey")
	check(progress.collected_ids.has(&"sun_key") and not is_instance_valid(item), "Contact takes the key once")
	check("SUN KEY FOUND" in notice.text and "Bridge" in notice.text, "Key tells the player where to return")
	check(not progress.collect(&"sun_key"), "Repeated collection must be a no-op")
	await touch("Shortcut")
	check(game.current_id == &"sanctum" and progress.opened_shortcuts.is_empty(), "Key alone cannot skip backtracking")
	await die_at_beacon()
	check(not game.current_room.has_node("SunKey") and progress.collected_ids.has(&"sun_key"), "Key survives death")
	await touch("WestDoor")
	var gate = game.current_room.get_node("WestGate")
	check(gate.has_key and not gate.opened, "Gate is ready but closed on return")
	check(not gate.get_node("Bars/CollisionShape2D").disabled, "Bars are still solid")
	player.position = Vector2(96, 480)
	Input.action_press("move_left")
	await ticks(25)
	Input.action_release("move_left")
	await ticks(8)
	check(player.position.x < -32 and gate.opened and gate.get_node("Bars/CollisionShape2D").disabled, "Can walk through the opened gate")
	check(progress.opened_shortcuts.has(&"sun_passage") and not game.current_room.get_node("Shortcut").locked, "Arch opens immediately")
	check(not progress.open_shortcut(&"sun_passage", &"sun_key"), "No second opening")
	await touch("Shortcut")
	check(game.current_id == &"sanctum" and game.current_entry == &"East", "Shortcut arrives clear of the reverse arch")
	check(not game.current_room.has_node("SunKey"), "Re-entry must not restore the key")
	await touch("Shortcut")
	check(game.current_id == &"bridge" and game.current_entry == &"Start", "Reverse shortcut is usable")
	check(game.current_room.get_node("WestGate/Bars/CollisionShape2D").disabled, "Gate restores before entry")
	await die_at_beacon()
	check(not game.current_room.get_node("Shortcut").locked, "Death preserves the opened passage")
	await touch("Shortcut")
	check(game.current_room.get_node("WestGate").opened and game.progress == progress, "One progression record per run")

	var restart := InputEventAction.new()
	restart.action = "restart"
	restart.pressed = true
	root.push_input(restart)
	await scene_changed
	await ticks(6)
	check(current_scene.progress != progress and current_scene.progress.collected_ids.is_empty(), "R creates fresh progression")
	check(current_scene.progress.opened_shortcuts.is_empty() and not current_scene.current_room.get_node("WestGate").opened, "Fresh gate locks")
	current_scene.travel(&"sanctum", &"East")
	await ticks(6)
	check(current_scene.current_room.has_node("SunKey") and current_scene.current_room.get_node("Shortcut").locked, "R restores the key and seal")
	print("UNLOCK TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
