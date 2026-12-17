extends "res://tests/route_driver.gd"

var sounds
var heard: Array[StringName] = []


func record(id: StringName) -> void:
	heard.append(id)
	if AudioServer.get_driver_name() != "Dummy":
		check(sounds.get_node(NodePath(id)).playing, "Real driver started " + id)


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func touch(target: String) -> void:
	player.position = game.current_room.get_node(target).position
	await ticks(8)


func run() -> void:
	sounds = root.get_node("Effects/Cues")
	sounds.triggered.connect(record)
	game = load("res://levels/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	await ticks(8)
	check(heard.is_empty(), "No cues on boot")
	check(not game.has_node("Feedback/Arrival"), "No exit cue at boot")
	await beacon()
	await reward()
	await exits()
	await threats()
	await vesper()
	game.free()
	print("CUE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func beacon() -> void:
	game.travel(&"sanctum", &"West")
	await ticks(8)
	await touch("Checkpoint")
	check(heard == [&"Arrival", &"Beacon"], "First checkpoint activation rings a bell")
	if AudioServer.get_driver_name() == "Dummy":
		check(not sounds.get_node("Beacon").playing, "Do not queue a silent mixer playback")
	check(game.current_room.has_node("BeaconPulse"), "New activation sends a visible pulse")
	await capture("beacon_pulse")
	heard.clear()
	await ticks(104)
	check(not game.current_room.has_node("BeaconPulse"), "Pulse expires")
	game._on_checkpoint(player, game.current_room.get_node("Checkpoint"))
	check(heard.is_empty() and not game.current_room.has_node("BeaconPulse"), "Lit beacon stays quiet")


func reward() -> void:
	var master := AudioServer.get_bus_index("Master")
	var was_muted := AudioServer.is_bus_mute(master)
	AudioServer.set_bus_mute(master, true)
	await touch("SunKey")
	check(heard == [&"Reward"], "Key starts the rising reward motif")
	check(game.current_room.has_node("RewardPulse") and "SUN KEY FOUND" in game._notice.text,
			"Reward stays visible when muted and the pickup is gone")
	await capture("key_pulse")
	AudioServer.set_bus_mute(master, was_muted)
	heard.clear()


func exits() -> void:
	await touch("Shortcut")
	check(heard == [&"Sealed"] and "SEALED" in game._notice.text,
			"Locked exit pairs a low knock with directions")
	heard.clear()
	game.transition_failed.connect(func(_reason): pass)
	game.travel(&"village", &"InvalidEntry")
	await ticks(8)
	check(not game.get_node("Feedback").has_node("Arrival"), "Rejected travel has no destination banner")
	check(heard.is_empty(), "Rejected travel stays silent")
	await touch("WestDoor")
	var banner = game.get_node_or_null("Feedback/Arrival")
	check(game.current_id == &"bridge" and heard == [&"Arrival"],
			"Committed exit sounds on arrival")
	check(banner != null and banner.is_visible_in_tree() and banner.text == "BRIDGE",
			"The destination is named on screen")
	check(game._notice.modulate.a == 0.0, "An old sealed message must not imply the new exit is locked")
	await capture("exit_cue")
	heard.clear()
	player.death_restart_delay = 0.05
	check(player.take_hit(999, Vector2.ZERO), "Start respawn")
	await ticks(95)
	check(not player.is_dead() and game.current_entry == &"Beacon", "Return to active beacon")
	check(heard.is_empty() and not game.has_node("Feedback/Arrival"), "Revival is not travel")


func threats() -> void:
	paused = true
	sounds.play(&"Reward")
	paused = false
	check(heard.is_empty(), "Pausing suppresses new cues")
	for kind in ["melee", "heavy", "ranged"]:
		var foe = load("res://enemies/%s_enemy.tscn" % kind).instantiate()
		foe.position = player.position + Vector2.RIGHT * 98
		game.current_room.add_child(foe)
		foe.set_physics_process(false)
		foe._set_state(foe.State.WINDUP)
		var expected := &"Spell" if kind == "ranged" else &"Steel"
		check(heard == [expected] and foe.warning, "A single warning starts with " + kind)
		if kind == "melee":
			await capture("guard_warning")
		if kind == "heavy":
			foe._set_state(foe.State.ATTACK)
		else:
			foe.take_hit(1, Vector2.RIGHT)
		check(not foe.warning and heard == [expected], "No stale warning on hit or release: " + kind)
		foe.free()
		heard.clear()
	await ticks(2)


func vesper() -> void:
	game.travel(&"village", &"Market")
	await ticks(10)
	var boss = game.current_room.get_node("Watchyard/Captain")
	var target = boss.get_node("Hurtbox")
	heard.clear()
	player.position = boss.position + Vector2.LEFT * 85
	await ticks(8)
	check(boss.warning_text == "CLEAVE" and heard == [&"Steel"], "Axe cue starts once before impact")
	target.take_hit(6, Vector2.RIGHT)
	for tick in 90:
		if boss.state == boss.State.CAST:
			break
		await physics_frame
	check(boss.warning_text.contains("JUMP") and heard == [&"Steel", &"Ignition", &"Spell"],
			"Phase transition has its own warning before the low fire spell")
	heard.clear()
	for cycle in 2:
		# Jump over the cast, then move behind the locked blade before it lands.
		await ticks(32)
		Input.action_press("jump")
		await ticks(24)
		Input.action_release("jump")
		for tick in 120:
			if boss.state == boss.State.WINDUP:
				break
			await physics_frame
		check(boss.state == boss.State.WINDUP, "Phase two returns to a cleave")
		player.position.x = boss.position.x - boss.facing * 85
		for tick in 120:
			if boss.state == boss.State.CAST:
				break
			await physics_frame
		check(player._health == player.max_health and heard == [&"Steel", &"Spell"],
				"Evade a full sequence without duplicate cues")
		heard.clear()
	target.take_hit(6, Vector2.RIGHT)
	target.take_hit(6, Vector2.RIGHT)
	check(heard == [&"Reward"], "One victory motif even on double lethal damage")
	await ticks(2)
