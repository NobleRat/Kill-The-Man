extends SceneTree

var failures := 0
var game
var player
var arrivals := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func check_arrival(room_id: StringName, entry_id: StringName) -> void:
	arrivals += 1
	check(room_id == game.current_id, "Room ID must match the committed scene")
	check(player == game.player and get_nodes_in_group("player") == [player], "One persistent player")
	check(game.get_node("Rooms").get_child_count() == 1 and game.get_node("Preview").get_child_count() == 0, "Only one live room")
	check(game.find_children("*", "Camera2D", true, false).size() == 1 and root.get_camera_2d() == game.camera, "One active camera")
	check(game.find_children("HUD", "CanvasLayer", true, false).size() == 1, "One HUD")
	var at: Vector2 = game.current_room.entry(entry_id).global_position
	check(player.global_position.distance_to(at) < 0.1, "Must arrive at the exact marker")
	check(player.velocity == Vector2.ZERO and not player._sword.is_busy(), "No momentum or residual attack")
	var camera: Camera2D = game.camera
	var bounds := Rect2(game.current_room.camera_bounds)
	var size := root.get_visible_rect().size / camera.zoom
	var view := Rect2(camera.get_screen_center_position() - size * 0.5, size)
	check(bounds.grow(1).encloses(view), "Camera must respect room bounds at %s" % size)
	check(view.has_point(at) and view.has_point(at + Vector2.UP * 96), "Whole player visible on arrival")


func cross(to_bridge: bool, first: bool) -> void:
	var old_room = game.current_room
	var count := arrivals
	var key := "move_left" if to_bridge else "move_right"
	var hops := 0
	Input.action_press(key)
	for tick in (540 if first else 90):
		await physics_frame
		if arrivals > count:
			break
		# Use the raised bypass and then clear the gap on the first full run.
		if first:
			var x: float = player.position.x
			if (hops == 0 and x >= 500) or (hops == 1 and x >= 1392):
				Input.action_press("jump")
				hops += 1
			elif Input.is_action_pressed("jump") and player.velocity.y >= 0:
				Input.action_release("jump")
	await ticks(3) # Keep moving away from the return trigger.
	Input.action_release(key)
	Input.action_release("jump")
	await ticks(6)
	check(arrivals == count + 1, "Exactly one arrival per crossing")
	check(game.current_id == (&"bridge" if to_bridge else &"sanctum"), "Wrong destination")
	check(not is_instance_valid(old_room), "Previous room must be freed")
	check(player._health == 93 and player.air_jumps == 2, "Health and configured abilities must persist")
	check(player.is_on_floor(), "Destination must have working floor collision")


func run() -> void:
	var scene := load("res://levels/game.tscn") as PackedScene
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1280, 720)
	game = scene.instantiate()
	game.room_changed.connect(check_arrival)
	player = game.get_node("Player")
	root.add_child(game)
	await ticks(5)
	check(game.current_id == &"bridge", "New route must start in Bridge")
	player.air_jumps = 2
	player.take_hit(7, Vector2.ZERO, 0.0)
	for trip in 10:
		if trip == 4:
			root.content_scale_size = Vector2i(1024, 768)
		if trip == 8:
			root.content_scale_size = Vector2i(2560, 1080)
		await cross(false, trip == 0)
		var shot = load("res://enemies/projectile.tscn").instantiate()
		shot.position = Vector2(800, 300)
		shot.velocity = Vector2.LEFT * 240
		game.current_room.add_child(shot)
		await cross(true, false)
		check(not is_instance_valid(shot), "Old projectile must not survive the doorway")
		check(game.current_room.get_node("Guard")._player == player, "Fresh guard must target the persistent player")
	check(arrivals == 21, "Initial placement plus ten round trips")
	game.free()

	game = scene.instantiate()
	game.start_room = &"sanctum"
	game.start_entry = &"West"
	player = game.get_node("Player")
	game.room_changed.connect(check_arrival)
	root.add_child(game)
	await ticks(5)
	check(game.current_id == &"sanctum" and player.is_on_floor(), "Can start in the second room")
	game.free()
	print("ROOM TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
