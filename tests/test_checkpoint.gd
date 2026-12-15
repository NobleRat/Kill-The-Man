extends SceneTree

var failures := 0
var game
var player
var changes := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func wait_for_recovery() -> void:
	for tick in 90:
		await physics_frame
		if not player.is_dead() and not game.transitioning:
			break
	check(not player.is_dead() and player._health == player.max_health, "Death must restore full HP")
	check(get_nodes_in_group("player") == [player], "Death must preserve the singleton player")


func run() -> void:
	change_scene_to_file("res://levels/game.tscn")
	await scene_changed
	game = current_scene
	player = game.player
	player.death_restart_delay = 0.05
	await ticks(6)
	game.room_changed.connect(func(_room, _entry): changes += 1)
	var original_guard = game.current_room.get_node("Guard")
	# Lethal damage in the exit's physics step cancels the door request.
	check(game.travel(&"sanctum", &"West"), "Door should queue")
	player.take_hit(999, Vector2.LEFT)
	check(not game.travel(&"sanctum", &"West"), "Dead player cannot travel")
	await wait_for_recovery()
	check(game.current_id == &"bridge" and game.current_entry == &"Start", "Start is the initial checkpoint")
	check(not is_instance_valid(original_guard) and changes == 1, "Exactly one encounter reset")

	# A nonlethal hit at a doorway must survive transfer, even during hitstop.
	var effects := root.get_node("Effects")
	effects.hitstop(0.05)
	effects.shake(8.0)
	game.travel(&"sanctum", &"West")
	player.take_hit(17, Vector2.RIGHT)
	await ticks(8)
	check(game.current_id == &"sanctum" and changes == 2, "Hitstop must not stall travel")
	check(player._health == 83 and player.velocity == Vector2.ZERO, "Carry damage but not knockback")
	check(game.camera.offset == Vector2.ZERO and effects._shake_strength == 0, "Previous shake must clear")
	check(game.checkpoint_room == &"bridge", "Simply entering Sanctum must not activate its beacon")

	# Re-entering an already activated beacon updates the local pit return.
	player.position = Vector2(1190, 416)
	await ticks(5)
	check(game.checkpoint_entry == &"Beacon", "Contact records the checkpoint")
	game.travel(&"bridge", &"East")
	await ticks(5)
	game.travel(&"sanctum", &"West")
	await ticks(5)
	check(game.current_room.get_node("Checkpoint").active, "Lit state survives unloading")
	player.position = Vector2(1190, 416)
	await ticks(5)
	player.position = Vector2(100, player.fall_limit + 100)
	await ticks(3)
	check(player.position.distance_to(Vector2(1200, 416)) < 1.0 and player._health == 83, "Local return updates on contact")

	# A removed checkpoint resource must not strand a dead player.
	var reasons := []
	game.transition_failed.connect(func(reason): reasons.append(reason))
	game.rooms.erase(&"sanctum")
	player._hurt_invincible_timer = 0.0
	player.take_hit(999, Vector2.LEFT)
	await wait_for_recovery()
	check(reasons.size() == 1 and game.current_entry == &"Start", "Invalid checkpoint falls back once")

	# R during the real-time death delay must win, with no callback into the new run.
	player.death_restart_delay = 0.1
	player.take_hit(999, Vector2.LEFT)
	var restart := InputEventAction.new()
	restart.action = "restart"
	restart.pressed = true
	root.push_input(restart)
	await scene_changed
	var new_game := current_scene
	await create_timer(0.2, true, false, true).timeout
	await ticks(6)
	check(not is_instance_valid(game) and current_scene == new_game, "Restart wins over pending recovery")
	check(new_game.current_entry == &"Start" and new_game.checkpoint_room == &"bridge", "New run resets checkpoint")
	check(get_nodes_in_group("player") == [new_game.player], "Restart must not duplicate players")
	print("CHECKPOINT TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
