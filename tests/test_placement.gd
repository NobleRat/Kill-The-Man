extends SceneTree

var failures := 0


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var level := Node2D.new()
	level.position = Vector2(250, 100)
	root.add_child(level)
	var player = load("res://player/player.tscn").instantiate()
	player.position = Vector2(90, 140)
	level.add_child(player)
	player._spawn_effect(player.JUMP_PUFF, Vector2.UP)
	check(level.get_child(-1).global_position == player.global_position, "Translated parent must not offset the puff")

	var room := Node2D.new()
	room.position = Vector2(-80, 40)
	level.add_child(room)
	player.effect_parent = room
	player.take_hit(17, Vector2.LEFT)
	player.place_at(Vector2(620, 420))
	check(player._health == 83 and player.is_invincible(), "Travel must preserve HP and damage protection")
	# Exercise the legacy ghost path explicitly; the fractured dash has an authored trail.
	player.get_node("Visual/FracturedDash").enabled = false
	player._start_dash()
	player._spawn_effect(player.DASH_DUST, Vector2.LEFT)
	check(room.get_child(0).get_script() == player.AFTERIMAGE, "Expected the original dash ghost, not dust")
	check(room.get_child(0)._layers.size() == 3, "Fallback ghost needs one body, head and gauntlet, not the entire sheet")
	check(room.get_child(0).global_position == player.global_position, "Ghost must belong to the active room")
	check(room.get_child(-1).global_position == player.global_position, "Dust must appear at the player's feet")
	player._sword.request_attack()
	player._dash_buffer_timer = 0.12
	player._jump_buffer_timer = 0.1
	player.set_travel_locked(true)
	var feet := Vector2(120, 450)
	player.place_at(feet)
	Input.action_press("dash")
	Input.action_press("attack")
	await physics_frame
	await physics_frame
	Input.action_release("dash")
	Input.action_release("attack")
	check(player.global_position == feet and player.velocity == Vector2.ZERO, "Travel must hold the player still")
	check(not player._is_dashing() and player._dash_buffer_timer == 0.0, "Active and buffered dash must reset")
	check(player._jump_buffer_timer == 0.0 and player._sword._buffer_timer == 0.0, "No stale jump or swing")
	check(player._visual.scale.abs() == Vector2.ONE * player.MODEL_SCALE, "No residual stretch")
	player.set_travel_locked(false)
	await physics_frame
	check(not player._sword.is_busy() and not player._is_dashing(), "No action may leak past the lock")

	player.death_restart_delay = 0.01
	player._hurt_invincible_timer = 0.0
	player.death_finished.connect(func(): player.place_at(feet, true))
	player.take_hit(999, Vector2.LEFT)
	check(player.is_dead(), "Lethal hit must still start death")
	await create_timer(0.05, true, false, true).timeout
	check(not player.is_dead() and player._health == player.max_health, "Death handler must revive in place")
	check(player.get_node("HUD/HealthDisplay/Text").text == "100 / 100", "Revival must update the HUD")
	check(not player._sword.locked and not player.is_invincible(), "Death locks must clear")
	check(player._material.get_shader_parameter("flash_amount") == 0.0, "Death flash must clear")
	level.free()
	print("PLACEMENT TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)
