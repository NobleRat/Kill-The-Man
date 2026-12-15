extends RefCounted
## One synchronous writer per slot. The directory is supplied by the caller, never by save data.

const SaveData := preload("res://save/save_data.gd")
const MAX_BYTES := 1024 * 1024
const ACTIVE := "save.json"
const BACKUP := "save.backup.json"
const TEMP := "save.tmp.json"
const STAGE := "save.stage.json"

class ReadResult:
	var error: Error
	var source: String
	var data: SaveData

	func _init(status: Error, filename: String, decoded: SaveData = null) -> void:
		error = status
		source = filename
		data = decoded


var _directory: String


func _init(directory := "user://") -> void:
	_directory = directory


func read_save() -> ReadResult:
	# Reading never repairs or rewrites a slot. Prefer committed data to a pending write.
	var failure := ReadResult.new(ERR_FILE_NOT_FOUND, ACTIVE)
	for filename in [ACTIVE, BACKUP, TEMP]:
		var result := _read(filename)
		if result.error == ERR_INVALID_DATA:
			if failure.error == ERR_FILE_NOT_FOUND:
				failure = result
		elif result.error != ERR_FILE_NOT_FOUND:
			return result # Includes unsupported versions and I/O errors.
	return failure


func _read(filename: String, expected := PackedByteArray()) -> ReadResult:
	var path := _directory.path_join(filename)
	if DirAccess.dir_exists_absolute(path):
		return ReadResult.new(ERR_FILE_CANT_OPEN, filename)
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return ReadResult.new(FileAccess.get_open_error(), filename)
	var length := file.get_length()
	if length > MAX_BYTES:
		file.close()
		return ReadResult.new(ERR_PARAMETER_RANGE_ERROR, filename)
	var bytes := file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return ReadResult.new(ERR_FILE_CANT_READ, filename)
	if not expected.is_empty() and bytes != expected:
		return ReadResult.new(ERR_INVALID_DATA, filename)
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return ReadResult.new(ERR_INVALID_DATA, filename)
	var json := JSON.new()
	if json.parse(text) != OK:
		return ReadResult.new(ERR_INVALID_DATA, filename)
	var decoded := SaveData.new()
	var error := decoded.parse(json.data)
	return ReadResult.new(error, filename, decoded if error == OK else null)


func write_save(snapshot: Dictionary) -> Error:
	var error := SaveData.new().parse(snapshot)
	if error != OK:
		return error

	var bytes := JSON.stringify(snapshot).to_utf8_buffer()
	if bytes.size() > MAX_BYTES:
		return ERR_PARAMETER_RANGE_ERROR

	# Check every path before moving anything. Never downgrade a newer slot.
	var states := {}
	for name in [ACTIVE, BACKUP, TEMP, STAGE]:
		error = _read(name).error
		if error not in [OK, ERR_FILE_NOT_FOUND, ERR_INVALID_DATA]:
			return error
		states[name] = error
	# Even a parseable leftover stage may have failed byte verification.
	for name in [STAGE, BACKUP, TEMP]:
		if states[name] == ERR_INVALID_DATA or (name == STAGE and states[name] == OK):
			error = _archive(name)
			if error != OK:
				return error
	if states[TEMP] == OK and states[ACTIVE] != OK and states[BACKUP] != OK:
		# An interrupted first write may be the only recoverable checkpoint.
		error = _rename(TEMP, BACKUP)
		if error != OK:
			return error

	error = _stage(bytes)
	if error != OK:
		return error
	error = _read(STAGE, bytes).error
	if error == ERR_INVALID_DATA:
		var archived := _archive(STAGE)
		return error if archived == OK else archived
	if error != OK:
		return error
	# Only verified bytes may enter the recovery set.
	error = _rename(STAGE, TEMP)
	if error != OK:
		return error
	if states[ACTIVE] == OK:
		error = _rename(ACTIVE, BACKUP)
	elif states[ACTIVE] == ERR_INVALID_DATA:
		error = _archive(ACTIVE)
	if error != OK:
		return error
	return _rename(TEMP, ACTIVE)


func _stage(bytes: PackedByteArray) -> Error:
	var file := FileAccess.open(_directory.path_join(STAGE), FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var written := file.store_buffer(bytes)
	file.close()
	if not written:
		return ERR_FILE_CANT_WRITE
	return OK


func _archive(filename: String) -> Error:
	var index := 1
	while true:
		var target := "%s.damaged.%d" % [filename, index]
		var path := _directory.path_join(target)
		if not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path):
			return _rename(filename, target)
		index += 1
	return FAILED


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(_directory.path_join(from), _directory.path_join(to))
