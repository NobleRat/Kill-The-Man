extends "res://tests/route_driver.gd"

const Manager := preload("res://save/save_manager.gd")
const Progress := preload("res://levels/run_progress.gd")
const ID := &"captain_vesper"
var store: Manager


func settle(ticks := 12) -> void:
	for tick in ticks:
		await physics_frame


func launch() -> void:
	if current_scene:
		current_scene.free()
	game = load("res://levels/run.tscn").instantiate()
	game.save_store = store
	root.add_child(game)
	current_scene = game
	player = game.player
	await settle()


func run() -> void:
	var dir := "user://captain_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(dir) != OK:
		quit(1)
		return
	store = Manager.new(dir)
	var old := Progress.new()
	for id in [&"bridge", &"sanctum", &"village"]:
		old.visited_rooms[id] = true
	var record := Manager.SaveData.snapshot(&"village", &"Market", old)
	check(store.write_save(record) == OK, "Seed pre-encounter Market save")
	await launch()
	check(game.current_entry == &"Market" and game.current_room.has_node("Guard"), "Load prior save with normal patrol")
	var captain = game.current_room.get_node_or_null("Watchyard/Captain")
	check(captain is CharacterBody2D, "Market must lead east to the watch captain")
	if captain:
		await encounter(captain)
		await save_retry(record, dir)
		check_bad_yard()
	current_scene.free()
	for file in DirAccess.get_files_at(dir):
		check(DirAccess.remove_absolute(dir.path_join(file)) == OK, "Remove fixture")
	check(DirAccess.remove_absolute(dir) == OK, "Remove private slot")
	print("CAPTAIN TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func encounter(captain) -> void:
	check(captain.state == captain.State.IDLE and player._health == player.max_health, "No ambush at the checkpoint")
	await walk_to(3440, true)
	await settle()
	check(captain.state != captain.State.IDLE and player.is_on_floor(), "Reach the active fight without jumping")
	for tick in 120:
		if captain.state == captain.State.WINDUP:
			break
		await physics_frame
	check(captain.state == captain.State.WINDUP and player._health == player.max_health, "Warning precedes the first blow")
	check(captain.warning_text == "CLEAVE", "Show the attack name during windup")
	await capture("captain_warning")
	await settle(60)
	check(player._health == player.max_health - 25, "The marked swing lands once for 25 HP")
	await settle(60)
	check(player.take_hit(player.max_health, Vector2.ZERO), "Losing the fight must cause death")
	await create_timer(player.death_restart_delay + 0.15, true, false, true).timeout
	await settle()
	check(game.current_entry == &"Market" and player._health == player.max_health,
		"Defeat revives at the Market")
	check(store.read_save().data.progress.defeated_encounters.is_empty(), "Failure cannot mark victory")
	var retry = game.current_room.get_node_or_null("Watchyard/Captain")
	check(retry != null and not is_instance_valid(captain), "Retry builds a fresh captain")
	if retry:
		await duel(retry)


func duel(captain) -> void:
	await walk_to(3510, true)
	await settle()
	var target = captain.get_node_or_null("Hurtbox")
	check(target is Area2D and target.has_method("take_hit"), "Captain needs a sword target")
	if not target:
		return
	check(captain.health.hp == 12, "Fresh attempt starts at full health")
	var sword = player.get_node("Visual/Sword")
	check(sword._hitbox.overlaps_area(target), "Approach within reach of captain")
	sword._check_hits()
	sword._check_hits()
	check(captain.health.hp == 11, "One hit per sword swing")
	target.take_hit(5, Vector2.RIGHT, 1.0)
	check(captain.state == captain.State.ENRAGE, "Half health interrupts the first phase")
	for tick in 1800:
		if captain.state == captain.State.CAST:
			break
		await physics_frame
	check(captain.state == captain.State.CAST and player._health == player.max_health, "Warn before the flame ring")
	check(captain.warning_text == "FIRE   /   JUMP", "Mark the fire and counterplay")
	await settle(32)
	await capture("captain_cast")
	await settle(28)
	check(player._health == player.max_health - 30, "Ground fire hits once for 30 HP")
	target.take_hit(6, Vector2.RIGHT)
	target.take_hit(6, Vector2.RIGHT)
	await settle()
	var yard = game.current_room.get_node("Watchyard")
	check(not is_instance_valid(captain) and yard.cleared, "Victory removes the captain and changes the yard")
	check(game.progress.defeated_encounters == {ID: true}, "Record exactly one permanent defeat")
	var saved := store.read_save()
	check(saved.error == OK and saved.data.progress.defeated_encounters.has(ID)
		and saved.data.checkpoint_entry == &"Market", "Victory autosaves before leaving, keeping Market")
	check(yard.standard_text == "WATCHYARD   /   CLAIMED", "Show victory after clearing the watch")
	await capture("captain_clear")
	check(game.travel(&"sanctum", &"Street"), "Leave the cleared village")
	await settle()
	check(game.travel(&"village", &"West"), "Revisit village")
	await settle()
	check_cleared()
	await launch()
	check(game.current_entry == &"Market" and not game._read_only, "Resume a recognized victory with saving enabled")
	check_cleared()


func check_cleared() -> void:
	var yard = game.current_room.get_node("Watchyard")
	check(not yard.has_node("Captain") and yard.cleared
		and yard.standard_text == "WATCHYARD   /   CLAIMED", "Defeated captain stays gone")
	check(game.current_room.has_node("Guard"), "Regular street patrol still resets")


func save_retry(record: Dictionary, dir: String) -> void:
	check(store.write_save(record) == OK, "Reset private slot for retry")
	await launch()
	await walk_to(3510, true)
	var captain = game.current_room.get_node("Watchyard/Captain")
	var target = captain.get_node("Hurtbox")
	target.take_hit(6, Vector2.RIGHT)
	await settle(80)
	check(captain.state == captain.State.CAST, "Jump test starts inside the cast")
	Input.action_press("jump")
	await settle(24)
	Input.action_release("jump")
	check(player._health == player.max_health and captain.state == captain.State.RECOVER,
		"Jumping clears the flame wave")
	var blocker := dir.path_join(Manager.STAGE)
	if DirAccess.make_dir_absolute(blocker) != OK:
		check(false, "Create save obstruction")
		return
	target.take_hit(6, Vector2.RIGHT)
	await settle()
	check(game._save_pending and game.progress.defeated_encounters.has(ID), "Failed write retains in-memory victory")
	check(store.read_save().data.progress.defeated_encounters.is_empty(), "Previous save remains intact")
	check(DirAccess.remove_absolute(blocker) == OK, "Remove obstruction")
	await walk_to(2368, false)
	await settle()
	check(not game._save_pending and store.read_save().data.progress.defeated_encounters.has(ID),
		"Touching Market retries victory save")


func check_bad_yard() -> void:
	var bad = game.rooms[&"village"].instantiate()
	bad.get_node("Watchyard/Captain").free()
	var impostor := Node2D.new()
	impostor.name = "Captain"
	bad.get_node("Watchyard").add_child(impostor)
	check(not bad.prepare(&"West").is_empty(), "Reject a misconfigured captain before activating the room")
	bad.free()
