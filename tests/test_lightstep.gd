extends SceneTree

var game
var player
var failures := 0
var lost_player := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func watch_camera() -> void:
	if game.transitioning or lost_player:
		return
	var screen := root.get_visible_rect()
	var head: Vector2 = root.canvas_transform * (player.global_position + Vector2.UP * 96)
	var feet: Vector2 = root.canvas_transform * player.global_position
	lost_player = not screen.has_point(head) or not screen.has_point(feet)
	check(not lost_player, "Player left the view at %s" % player.global_position)


func jump_to(floor_y: float, cut := false) -> void:
	Input.action_press("jump")
	await ticks(2)
	if cut:
		Input.action_release("jump")
	for i in 60:
		await physics_frame
		if player.is_on_floor():
			break
		if player.velocity.y >= 0 and Input.is_action_pressed("jump"):
			Input.action_release("jump")
	check(player.is_on_floor() and absf(player.position.y - floor_y) < 1.0,
			"Expected a landing at y = %s, got %s" % [floor_y, player.position])


func cross_high_path(right: bool) -> void:
	game.travel(&"bridge", &"Start" if right else &"East")
	await ticks(6)
	check(not game.current_room.has_node("LightstepCrest"), "Returning cannot duplicate the crest")
	await jump_to(480, true) # Releasing early leaves the one-way step overhead.
	var key := "move_right" if right else "move_left"
	Input.action_press(key)
	await jump_to(320)
	await jump_to(160)
	var crossed_guard := false
	var crossed_pit := false
	for i in 360:
		await physics_frame
		if not player.is_on_floor():
			break
		if absf(player.position.y - 160) < 1.0:
			if not crossed_pit and absf(player.position.x - 1520) < 5:
				var edge := root.canvas_transform * Vector2(1440, 480)
				check(root.get_visible_rect().has_point(edge), "The lower pit must stay visible from the high span")
			crossed_guard = crossed_guard or absf(player.position.x - 880) < 5
			crossed_pit = crossed_pit or absf(player.position.x - 1520) < 5
	check(crossed_guard and crossed_pit and player._health == 100, "Walk safely above both obstacles")
	check(not player.is_on_floor(), "Must walk off the far end")
	await ticks(2)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	Input.action_release(key)
	check(player.velocity.y < -1300 and player._air_jumps_left == 1, "Coyote jump must keep the extra jump")
	await ticks(5)
	check(game.camera.position.y == -156.0, "Jumping off the span restores normal camera lead")


func air_dash(immediate_wall := false) -> void:
	Input.action_press("dash")
	await ticks(2)
	Input.action_release("dash")
	if immediate_wall:
		# The longer third dash reaches the bars or the TestLevel block on tick one.
		check(not player.is_on_floor() and player.is_on_wall() and not player._is_dashing(),
			"An airborne dash into a wall must stop on contact")
		check(is_equal_approx(player._dash_invincible_timer, player.dash_invincibility_time)
			and is_equal_approx(player._dash_cooldown_timer, player.dash_cooldown),
			"The blocked dash must actually fire and start cooldown")
		return
	check(player._is_dashing() and not player.is_on_floor(), "Dash should start in the air")
	for i in 14:
		await physics_frame
		if not player._is_dashing():
			break
	check(player._dash_cooldown_timer > 0.0, "Dash ends in cooldown")


func check_air_chain(direction := "move_right", third_hits_wall := false) -> void:
	Input.action_press(direction)
	Input.action_press("jump")
	await ticks(16)
	check(not player.is_on_floor() and player._air_jumps_left == 1, "Standard ground jump available")
	await air_dash()
	var jump := InputEventAction.new()
	jump.action = "jump"
	jump.pressed = true
	root.push_input(jump)
	await physics_frame
	check(player._air_jumps_left == 0 and player.velocity.y < 0, "Second jump must fire in the air")
	check(player._dash_cooldown_timer <= 0.0, "Air jump refreshes dash")
	await ticks(12) # Gain enough height to stay airborne for the next cooldown.
	await air_dash()
	Input.action_release("jump")
	for i in 24:
		await physics_frame
		if player._dash_cooldown_timer <= 0.0:
			break
	await air_dash(third_hits_wall)
	Input.action_release(direction)
	check(player._air_jumps_left == 0, "Repeated air dashes do not refill jumps")


func run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1152, 648)
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	player = game.player
	await ticks(6)
	await jump_to(480)
	check(game.progress.unlocked_abilities.is_empty(), "Fresh run starts without Lightstep")
	for path in game.current_room.light_paths:
		check(path.get_node("CollisionShape2D").disabled, "Dormant paths must have no collision")
	# Even jumping from the original upper ledge and chaining three dashes
	# must not reach the crest from above the bars.
	player.position = Vector2(620, 320)
	await ticks(6)
	await check_air_chain("move_left", true)
	await ticks(50)
	check(player.position.x >= 20 and player.is_on_floor(), "The roof closes the aerial route into the vault")
	check(game.progress.collected_ids.is_empty(), "No reward before opening the gate")

	# Isolate the gate and traversal reward from the trip to the Sanctum.
	game.progress.collect(&"sun_key")
	game.travel(&"bridge", &"Start")
	await ticks(6)
	Input.action_press("move_left")
	for i in 110:
		await physics_frame
		if player.position.x < -200:
			break
	Input.action_release("move_left")
	await ticks(8)
	check(game.progress.opened_shortcuts.has(&"sun_passage"), "Must reach the crest through the gate")
	check(game.progress.collected_ids.has(&"lightstep_crest"), "Collect the crest by contact")
	check(game.progress.unlocked_abilities.has(&"lightstep"), "Crest grants the passive ability")
	check(not game.progress.collect(&"lightstep_crest", &"other"), "Cannot claim an item twice")
	check(game.progress.unlocked_abilities.size() == 1, "Reject the second grant atomically")
	for path in game.current_room.light_paths:
		var collider := path.get_node("CollisionShape2D") as CollisionShape2D
		check(not collider.disabled and collider.one_way_collision, "Unlock the current room immediately")
		check(collider.shape.size.x == path.width, "Each span needs an independent shape")

	physics_frame.connect(watch_camera)
	await cross_high_path(true)
	await cross_high_path(false)
	game.travel(&"bridge", &"Start")
	await ticks(6)
	# Start above the span so touching down cannot refill the air jump mid-test.
	Input.action_press("move_right")
	await jump_to(320)
	await jump_to(160)
	Input.action_release("move_right")
	await ticks(8)
	await check_air_chain()
	physics_frame.disconnect(watch_camera)
	for level in ["test_level", "tile_level"]:
		change_scene_to_file("res://levels/%s.tscn" % level)
		await scene_changed
		player = current_scene.get_node("Player")
		await ticks(6)
		await check_air_chain("move_right", level == "test_level")
	print("LIGHTSTEP TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
