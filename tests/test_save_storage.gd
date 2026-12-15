extends SceneTree

const RunProgress := preload("res://levels/run_progress.gd")
const SaveData := preload("res://save/save_data.gd")
const SaveManager := preload("res://save/save_manager.gd")

# Inject failures at filesystem boundaries while exercising real files and read-back.
class WrongStage extends SaveManager:
	func _stage(bytes: PackedByteArray) -> Error:
		var changed := bytes.get_string_from_utf8().replace("Beacon", "Wrong")
		return super._stage(changed.to_utf8_buffer())


class FailedQuarantine extends WrongStage:
	func _rename(_from: String, _to: String) -> Error:
		return ERR_FILE_CANT_WRITE


class FailedCommit extends SaveManager:
	func _rename(from: String, to: String) -> Error:
		if to == ACTIVE:
			return ERR_FILE_CANT_WRITE
		return super._rename(from, to)


var store: SaveManager
var failures := 0
var folder: String
var first := SaveData.snapshot(&"bridge", &"Start", RunProgress.new())
var second := SaveData.snapshot(&"sanctum", &"Beacon", RunProgress.new())


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _initialize() -> void:
	folder = "user://storage_test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	store = SaveManager.new(folder)
	test_rotation()
	clear_slot()
	test_recovery()
	clear_slot()
	test_preservation()
	clear_slot()
	test_failed_writes()
	clear_slot()
	test_failed_quarantine()
	clear_slot()
	test_limits()
	clear_slot()
	check(DirAccess.remove_absolute(folder) == OK, "Remove test folder")
	print("SAVE STORAGE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(failures)


func clear_slot() -> void:
	for file in DirAccess.get_files_at(folder):
		check(DirAccess.remove_absolute(folder.path_join(file)) == OK, "Remove isolated fixture")


func text(name: String) -> String:
	var path := folder.path_join(name)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func fixture(name: String, content: String) -> void:
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	check(file != null and file.store_string(content), "Write isolated fixture: " + name)
	if file:
		file.close()


func test_rotation() -> void:
	check(store.read_save().error == ERR_FILE_NOT_FOUND, "Fresh slot is empty")
	check(store.write_save(first) == OK, "Write initial checkpoint")
	var original := text("save.json")
	check(not original.is_empty(), "Active file exists")
	check(store.write_save(second) == OK, "Update checkpoint")
	var result := SaveManager.new(folder).read_save()
	check(result.error == OK and result.data.checkpoint_entry == &"Beacon", "Reopen the saved checkpoint")
	check(text("save.backup.json") == original, "Backup holds previous active bytes")
	var current := text("save.json")
	check(store.write_save(first) == OK and text("save.backup.json") == current, "Rotate again")
	check(not FileAccess.file_exists(folder.path_join("save.tmp.json")), "No temporary file after commit")
	check(store.write_save({}) == ERR_INVALID_DATA and text("save.json") == original, "Reject malformed input before touching disk")


func test_recovery() -> void:
	var previous := JSON.stringify(first)
	var next := JSON.stringify(second)
	fixture("save.tmp.json", next)
	var result := store.read_save()
	check(result.error == OK and result.source == "save.tmp.json", "Recover interrupted first write")
	fixture("save.backup.json", previous)
	result = store.read_save()
	check(result.error == OK and result.source == "save.backup.json" and result.data.checkpoint_entry == &"Start", "Committed backup beats pending write")
	fixture("save.json", next)
	check(store.read_save().source == "save.json", "Active wins over fallback copies")
	for broken in ["", "{", "{}", "[1]"]:
		fixture("save.json", broken)
		result = store.read_save()
		check(result.error == OK and result.source == "save.backup.json", "Recover when active is damaged")
		check(text("save.json") == broken and text("save.backup.json") == previous, "Recovery is read only")
	fixture("save.tmp.json", "{")
	fixture("save.backup.json", "[]")
	result = store.read_save()
	check(result.error == ERR_INVALID_DATA and result.data == null, "No usable file is distinct from empty slot")
	fixture("save.json", previous)
	fixture("save.backup.json", next)
	for version in [0, 2]:
		fixture("save.json", JSON.stringify({"version": version}))
		check(store.read_save().error == ERR_UNAVAILABLE, "Do not silently downgrade an unsupported active save")


func test_preservation() -> void:
	var future := JSON.stringify({"version": 2})
	for name in ["save.json", "save.backup.json", "save.tmp.json", "save.stage.json"]:
		fixture("save.json", JSON.stringify(first))
		fixture(name, future)
		check(store.write_save(second) == ERR_UNAVAILABLE and text(name) == future, "Protect unsupported " + name)
		clear_slot()
	fixture("save.json", "bad active")
	fixture("save.backup.json", "bad backup")
	fixture("save.tmp.json", JSON.stringify(first))
	check(store.write_save(second) == OK, "Can save after recovering a temporary file")
	check(text("save.backup.json") == JSON.stringify(first), "Do not truncate the only good temporary copy")
	fixture("save.json", "later damage")
	fixture("save.tmp.json", "short")
	check(store.write_save(second) == OK, "Can replace damaged files without losing evidence")
	check(text("save.backup.json") == JSON.stringify(first), "Damaged active never replaces valid backup")
	var contents := []
	for name in DirAccess.get_files_at(folder):
		contents.append(text(name))
	for old in ["bad active", "bad backup", "later damage", "short"]:
		check(old in contents, "Preserve original bytes: " + old)


func test_failed_writes() -> void:
	check(store.write_save(first) == OK, "Create a known-good save")
	var original := text("save.json")
	var blocker := folder.path_join("save.stage.json")
	check(DirAccess.make_dir_absolute(blocker) == OK, "Block temporary file creation")
	check(store.write_save(second) != OK and text("save.json") == original, "Real write failure leaves active intact")
	check(DirAccess.remove_absolute(blocker) == OK, "Remove blocker")
	check(WrongStage.new(folder).write_save(second) != OK, "A valid but different temporary save must not commit")
	check(text("save.json") == original, "Verify staged data before rotating active")
	check(FailedCommit.new(folder).write_save(second) == ERR_FILE_CANT_WRITE, "Report final rename failure")
	var result := SaveManager.new(folder).read_save()
	check(result.error == OK and result.source == "save.backup.json" and result.data.checkpoint_entry == &"Start", "Old checkpoint survives failed commit")
	check(store.write_save(second) == OK and text("save.backup.json") == original, "Retry preserves backup")
	check(store.read_save().source == "save.json", "Successful retry restores active")


func test_failed_quarantine() -> void:
	check(FailedQuarantine.new(folder).write_save(second) != OK, "Reject a mismatched first write even if quarantine fails")
	check("Wrong" in text("save.stage.json"), "Rejected data remains only in staging after failed quarantine")
	var reopened := SaveManager.new(folder).read_save()
	check(reopened.error == ERR_FILE_NOT_FOUND and reopened.data == null, "Rejected staging bytes must never be recoverable")
	check(store.write_save(first) == OK and text("save.backup.json").is_empty(), "Retry must not promote a rejected checkpoint to backup")


func test_limits() -> void:
	var oversized := " ".repeat(1024 * 1024) + JSON.stringify(first)
	fixture("save.json", oversized)
	check(store.read_save().error == ERR_PARAMETER_RANGE_ERROR, "Bound file reads before parsing")
	check(store.write_save(second) == ERR_PARAMETER_RANGE_ERROR and text("save.json") == oversized, "Leave oversized files untouched")
	clear_slot()
	var huge := first.duplicate(true)
	huge.visited_rooms = ["a".repeat(1024 * 1024)]
	check(store.write_save(huge) == ERR_PARAMETER_RANGE_ERROR and DirAccess.get_files_at(folder).is_empty(), "Do not stage an unreadable snapshot")
