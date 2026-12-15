extends RefCounted
## Versioned JSON-compatible values only. No file or scene access.

const RunProgress := preload("res://levels/run_progress.gd")
const VERSION := 1
const ID_SETS := [
	"collected_ids", "unlocked_abilities", "opened_shortcuts", "visited_rooms", "defeated_encounters",
]

var checkpoint_room: StringName
var checkpoint_entry: StringName
var progress: RunProgress


static func snapshot(room: StringName, entry: StringName, source: RunProgress) -> Dictionary:
	var data := {"version": VERSION, "checkpoint_room": String(room), "checkpoint_entry": String(entry)}
	for field in ID_SETS:
		var ids := []
		for id in source[field]:
			ids.append(String(id))
		ids.sort()
		data[field] = ids
	return data if _validate(data) == OK else {}


func parse(data: Variant) -> Error:
	var error := _validate(data)
	if error != OK:
		return error
	var candidate := RunProgress.new()
	for field in ID_SETS:
		for id in data[field]:
			candidate[field][StringName(id)] = true
	checkpoint_room = StringName(data.checkpoint_room)
	checkpoint_entry = StringName(data.checkpoint_entry)
	progress = candidate
	return OK


static func _valid_id(value: Variant) -> bool:
	return value is String and value.is_valid_ascii_identifier()


static func _validate(data: Variant) -> Error:
	if not data is Dictionary:
		return ERR_INVALID_DATA
	# Godot parses JSON numbers as floats, even for an integer schema version.
	var version: Variant = data.get("version")
	if not (version is int or version is float) or not is_finite(version) or version != floor(version):
		return ERR_INVALID_DATA
	if version != VERSION:
		return ERR_UNAVAILABLE
	# Require exactly the version, checkpoint pair and five ID arrays.
	if data.size() != 3 + ID_SETS.size():
		return ERR_INVALID_DATA
	if not _valid_id(data.get("checkpoint_room")) or not _valid_id(data.get("checkpoint_entry")):
		return ERR_INVALID_DATA
	for field in ID_SETS:
		if not data.get(field) is Array:
			return ERR_INVALID_DATA
		for id in data[field]:
			if not _valid_id(id):
				return ERR_INVALID_DATA
	return OK
