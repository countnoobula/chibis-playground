class_name ColonySaveStore
extends RefCounted

## Persists a world and its player records in one snapshot. Only plain Variants
## cross this boundary. The previous snapshot covers an interrupted replacement.

const FIRST_STEPS_PATH := "user://worlds/first_steps.save"

var path: String


func _init(save_path: String = FIRST_STEPS_PATH) -> void:
	path = save_path


func read() -> Dictionary:
	if path.is_empty():
		return {"error": ERR_FILE_NOT_FOUND}
	var current := _read_file(path)
	if current.error == OK:
		return current
	var previous := _read_file(path + ".previous")
	if previous.error == OK:
		return previous
	return previous if current.error == ERR_FILE_NOT_FOUND else current


func write(snapshot: Dictionary) -> Error:
	if path.is_empty():
		return OK
	var absolute_path := ProjectSettings.globalize_path(path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	if directory_error != OK:
		return directory_error
	var pending_path := absolute_path + ".pending"
	var pending := FileAccess.open(pending_path, FileAccess.WRITE)
	if pending == null:
		return FileAccess.get_open_error()
	pending.store_var(snapshot, false)
	pending.flush()
	var write_error := pending.get_error()
	pending.close()
	if write_error != OK:
		return write_error

	var previous_path := absolute_path + ".previous"
	if FileAccess.file_exists(absolute_path):
		var backup_error: Error
		if _read_file(absolute_path).error == OK:
			if FileAccess.file_exists(previous_path):
				backup_error = DirAccess.remove_absolute(previous_path)
				if backup_error != OK:
					return backup_error
			backup_error = DirAccess.rename_absolute(absolute_path, previous_path)
		else:
			backup_error = DirAccess.remove_absolute(absolute_path)
		if backup_error != OK:
			return backup_error
	var replace_error := DirAccess.rename_absolute(pending_path, absolute_path)
	if replace_error != OK and FileAccess.file_exists(previous_path):
		DirAccess.rename_absolute(previous_path, absolute_path)
	return replace_error


func _read_file(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"error": ERR_FILE_NOT_FOUND}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {"error": FileAccess.get_open_error()}
	if file.get_length() < 8 or file.get_32() != file.get_length() - 4:
		return {"error": ERR_FILE_CORRUPT}
	file.seek(0)
	var value: Variant = file.get_var(false)
	if not value is Dictionary:
		return {"error": ERR_FILE_CORRUPT}
	return {"error": OK, "snapshot": value}
