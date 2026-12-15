extends SceneTree

var failures := 0
var errors: Array[String] = []
var game


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func expect_rejection(id: StringName, entry: StringName, reason: String) -> void:
	var previous = game.current_room
	errors.clear()
	check(game.travel(id, entry), "First request must be accepted for validation")
	check(not game.travel(&"sanctum", &"West"), "A second simultaneous request must be ignored")
	for tick in 8:
		await physics_frame
		if not game.transitioning:
			break
	check(errors.size() == 1 and reason in errors[0], "Expected '%s', got %s" % [reason, errors])
	check(previous == game.current_room and is_instance_valid(previous), "Failure must leave source intact")
	check(game.get_node("Preview").get_child_count() == 0, "Rejected candidate must be discarded")
	check(not game.transitioning and game.player.is_physics_processing(), "Failure must release input")
	check(get_nodes_in_group("player") == [game.player], "Invalid destination cannot add a second player")


func broken_room(at: Vector2, duplicate := false) -> PackedScene:
	var room = game.rooms[&"sanctum"].instantiate()
	room.get_node("Entries/West").position = at
	if duplicate:
		var extra = load("res://player/player.tscn").instantiate()
		room.add_child(extra)
		extra.owner = room
	var result := PackedScene.new()
	check(result.pack(room) == OK, "Fixture must pack")
	room.free()
	return result


func broken_unlock(node_name: String, field: String) -> PackedScene:
	var room = game.rooms[&"bridge"].instantiate()
	if field.is_empty():
		var copy = room.get_node(node_name).duplicate()
		room.add_child(copy)
		copy.owner = room
	else:
		room.get_node(node_name).set(field, &"")
	var scene := PackedScene.new()
	check(scene.pack(room) == OK, "Progression fixture must pack")
	room.free()
	return scene


func run() -> void:
	game = load("res://levels/game.tscn").instantiate()
	game.transition_failed.connect(func(reason): errors.append(reason))
	root.add_child(game)
	for tick in 5:
		await physics_frame
	await expect_rejection(&"absent", &"West", "Unknown room")
	await expect_rejection(&"sanctum", &"Missing", "Missing entry")
	game.rooms[&"invalid"] = load("res://levels/test_level.tscn")
	await expect_rejection(&"invalid", &"Start", "room script")
	game.rooms[&"invalid"] = broken_room(Vector2(272, 480), true)
	await expect_rejection(&"invalid", &"West", "own player")
	game.rooms[&"invalid"] = broken_room(Vector2(-30, 480))
	await expect_rejection(&"invalid", &"West", "bounds")
	game.rooms[&"invalid"] = broken_room(Vector2(96, 480))
	await expect_rejection(&"invalid", &"West", "intersects")
	game.rooms[&"invalid"] = broken_room(Vector2(1584, 480))
	await expect_rejection(&"invalid", &"West", "intersects")
	check(game.progress.collected_ids.is_empty(), "A preview must never collect the key")
	game.rooms[&"invalid"] = broken_room(Vector2(1200, 480))
	await expect_rejection(&"invalid", &"West", "intersects")
	game.rooms[&"invalid"] = broken_room(Vector2(272, 300))
	await expect_rejection(&"invalid", &"West", "ground")
	game.rooms[&"invalid"] = broken_unlock("WestGate", "required_item")
	await expect_rejection(&"invalid", &"Start", "required item")
	game.rooms[&"invalid"] = broken_unlock("HighPath", "ability_id")
	await expect_rejection(&"invalid", &"Start", "ability ID")
	game.rooms[&"invalid"] = broken_unlock("LightstepCrest", "item_id")
	await expect_rejection(&"invalid", &"Start", "item ID")
	game.rooms[&"invalid"] = broken_unlock("LightstepCrest", "")
	await expect_rejection(&"invalid", &"Start", "Duplicate pickup")
	Input.action_press("move_right")
	for tick in 10:
		await physics_frame
	Input.action_release("move_right")
	check(game.player.position.x > 250, "Player can leave a broken door")
	check(game.progress.visited_rooms == {&"bridge": true}, "Only the starting room counts before a successful transfer")
	check(game.travel(&"sanctum", &"West"), "A valid retry must work")
	for tick in 5:
		await physics_frame
	check(game.current_id == &"sanctum" and not game.transitioning, "Retry must finish")
	check(game.progress.visited_rooms == {&"bridge": true, &"sanctum": true}, "Commit adds the destination to visited rooms")
	game.free()
	print("ROOM VALIDATION TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
