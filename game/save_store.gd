class_name SaveStore
extends RefCounted
## Reads and writes the save file as JSON (design §4). The user folder is
## %APPDATA%\Duizendpoot on Windows (custom user dir in project.godot).
## Writing goes to a .tmp file first and keeps the previous save as .bak;
## reading falls back to the .bak if the main file is missing or broken.

const VERSION := 1

var path: String


func _init(save_path := "user://save.json") -> void:
	path = save_path


func backup_path() -> String:
	return path + ".bak"


func write(data: Dictionary) -> bool:
	var d := data.duplicate(true)
	d["version"] = VERSION
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: can't write %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		DirAccess.rename_absolute(path, backup_path())
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("Save failed: can't rename %s (error %d)" % [tmp, err])
		return false
	return true


## The saved data, or {} if there is no usable save yet.
func read() -> Dictionary:
	var d := _read_file(path)
	if d.is_empty() and FileAccess.file_exists(backup_path()):
		push_warning("Save file missing or broken; using the backup.")
		d = _read_file(backup_path())
	return d


static func _read_file(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK:
		return {}
	if json.data is Dictionary:
		return json.data
	return {}
