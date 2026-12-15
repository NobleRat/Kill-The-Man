extends SceneTree

# Run with a rendering driver and -- --capture-route to record the visual checks.
var failures := 0
var game
var player


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func capture(label: String) -> void:
	if "--capture-route" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png("res://.godot/route_%s.png" % label) == OK, "Could not capture " + label)


func walk_to(x: float, right: bool, jumps: Array = []) -> void:
	var key := "move_right" if right else "move_left"
	var next := 0
	Input.action_press(key)
	for tick in 540:
		await physics_frame
		var pos: float = player.global_position.x
		if (pos >= x if right else pos <= x):
			break
		if next < jumps.size() and (pos >= jumps[next] if right else pos <= jumps[next]):
			Input.action_press("jump")
			next += 1
		elif Input.is_action_pressed("jump") and player.velocity.y >= 0:
			Input.action_release("jump")
	Input.action_release(key)
	Input.action_release("jump")
	check(absf(player.position.x - x) < 10.0, "Walk failed near x = %s, at %s" % [x, player.position])


func cross_door(right: bool, expected_hp := 10) -> void:
	var old_room := game.current_id as StringName
	var key := "move_right" if right else "move_left"
	Input.action_press(key)
	for tick in 250:
		await physics_frame
		if game.current_id != old_room and not game.transitioning:
			break
	Input.action_release(key)
	check(game.current_id != old_room and game.player == player, "Door must carry the same player")
	check(player._health == expected_hp, "Door must preserve HP")
	check(root.get_visible_rect().has_point(root.canvas_transform * player.position), "Arrival must be visible")
