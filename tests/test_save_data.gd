extends SceneTree

const RunProgress := preload("res://levels/run_progress.gd")
const SaveData := preload("res://save/save_data.gd")

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	test_round_trip()
	test_validation()
	test_malformed_data()
	print("SAVE DATA TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func test_round_trip() -> void:
	var progress = RunProgress.new()
	progress.collect(&"sun_key")
	progress.open_shortcut(&"sun_passage", &"sun_key")
	progress.collect(&"lightstep_crest", &"lightstep")
	progress.visited_rooms[&"sanctum"] = true
	progress.visited_rooms[&"bridge"] = true
	progress.defeated_encounters[&"test_encounter"] = true
	var snapshot: Dictionary = SaveData.snapshot(&"sanctum", &"Beacon", progress)
	check(snapshot == {
		"version": 1, "checkpoint_room": "sanctum", "checkpoint_entry": "Beacon",
		"collected_ids": ["lightstep_crest", "sun_key"], "unlocked_abilities": ["lightstep"],
		"opened_shortcuts": ["sun_passage"], "visited_rooms": ["bridge", "sanctum"],
		"defeated_encounters": ["test_encounter"],
	}, "Only stable checkpoint and sorted permanent IDs belong in v1")
	var decoded := SaveData.new()
	check(decoded.parse(JSON.parse_string(JSON.stringify(snapshot))) == OK, "JSON round trip")
	check(decoded.checkpoint_room == &"sanctum" and decoded.checkpoint_entry == &"Beacon", "Checkpoint case survives")
	check(decoded.progress.collected_ids == progress.collected_ids and decoded.progress.unlocked_abilities == progress.unlocked_abilities, "Both rewards survive")
	check(decoded.progress.opened_shortcuts == progress.opened_shortcuts and decoded.progress.visited_rooms == progress.visited_rooms, "Travel state survives")
	check(decoded.progress.defeated_encounters == progress.defeated_encounters, "Unique encounter survives")
	progress.collected_ids.clear()
	check(not decoded.progress.collect(&"sun_key") and snapshot.collected_ids.size() == 2, "No shared state or repeat grant")


func test_validation() -> void:
	var source := RunProgress.new()
	var fresh := SaveData.snapshot(&"bridge", &"Start", source)
	var decoded := SaveData.new()
	check(decoded.parse(fresh) == OK and decoded.progress.collected_ids.is_empty(), "Fresh run is valid")
	var duplicate := fresh.duplicate(true)
	duplicate.visited_rooms = ["bridge", "bridge"]
	check(decoded.parse(duplicate) == OK and decoded.progress.visited_rooms.size() == 1, "Duplicate IDs collapse")
	var previous := decoded.progress
	for version in [0, 2, 2.0]:
		var other := fresh.duplicate(true)
		other.version = version
		check(decoded.parse(other) == ERR_UNAVAILABLE, "Unsupported version: %s" % version)
	var invalid := fresh.duplicate(true)
	invalid.checkpoint_room = "sanctum"
	invalid.defeated_encounters = ["first", ""]
	check(decoded.parse(invalid) == ERR_INVALID_DATA, "Reject a bad ID in the final set")
	check(decoded.progress == previous and decoded.checkpoint_room == &"bridge", "No partial replacement")
	check(SaveData.snapshot(&"", &"Start", source).is_empty(), "Cannot export an empty room ID")
	source.visited_rooms[&"res://bad.tscn"] = true
	check(SaveData.snapshot(&"bridge", &"Start", source).is_empty(), "Paths are not stable IDs")


func test_malformed_data() -> void:
	var decoded := SaveData.new()
	var fresh := SaveData.snapshot(&"bridge", &"Start", RunProgress.new())
	for root_value in [null, false, 1, "", [], {}]:
		check(decoded.parse(root_value) == ERR_INVALID_DATA, "Expected a complete dictionary")
	for field in fresh:
		var incomplete := fresh.duplicate(true)
		incomplete.erase(field)
		check(decoded.parse(incomplete) == ERR_INVALID_DATA, "Missing field: " + field)
	for change in [
		{"version": true}, {"version": "1"}, {"version": 1.5}, {"version": INF},
		{"checkpoint_room": 42}, {"checkpoint_entry": " "}, {"visited_rooms": {}},
		{"opened_shortcuts": [null]}, {"collected_ids": ["sun_key", 1]},
		{"unlocked_abilities": ["res://path"]}, {"player_position": [0, 0]},
	]:
		var bad := fresh.duplicate(true)
		bad.merge(change, true)
		check(decoded.parse(bad) == ERR_INVALID_DATA, "Invalid v1 field: %s" % [change])
	check(decoded.progress == null, "Rejected data must not create a run")
