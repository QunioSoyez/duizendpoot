class_name Settings
extends RefCounted
## App settings (design §4, §9 Round 8 P3): pet size, sound, the chase switch and
## "first run done". Kept in settings.cfg next to the save (%APPDATA%\Duizendpoot
## on Windows), separate from the pet, so resetting the pet keeps them.
## A missing or broken file just means the defaults.

const SIZES := [2, 3]  # tray "Pet size" choices (whole numbers only: no blurry pixels)

var path: String
var pet_scale := 0          # 0 = not chosen yet: use tuning [pet] scale
var sound_on := false       # muted by default (design §2)
var chase_on := true        # "Chase mouse" master switch
var first_run_done := false # the first-start hello banner has been shown (Phase 7 step 6)


func _init(settings_path := "user://settings.cfg") -> void:
	path = settings_path


func load_file() -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	pet_scale = clean_scale(cf.get_value("pet", "scale", 0))
	sound_on = _flag(cf.get_value("sound", "on", false), false)
	chase_on = _flag(cf.get_value("pet", "chase", true), true)
	first_run_done = _flag(cf.get_value("app", "first_run_done", false), false)


func save_file() -> bool:
	var cf := ConfigFile.new()
	cf.set_value("pet", "scale", pet_scale)
	cf.set_value("pet", "chase", chase_on)
	cf.set_value("sound", "on", sound_on)
	cf.set_value("app", "first_run_done", first_run_done)
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var err := cf.save(path)
	if err != OK:
		push_error("Settings not saved: %s (error %d)" % [path, err])
	return err == OK


## The pet size to use: the tray choice, or `fallback` (tuning) if none was made.
func scale_or(fallback: int) -> int:
	return pet_scale if pet_scale > 0 else maxi(1, fallback)


## Start with Windows (design §9 Round 8 P7): the HKCU Run value for this exe,
## the path quoted (it may have spaces) and with Windows backslashes. The setting
## itself lives in the registry (DuizWin get_run_value / set_run_value), not here.
static func run_command(exe_path: String) -> String:
	return "\"%s\"" % exe_path.replace("/", "\\")


## A true/false value from the file; anything else = `fallback`.
static func _flag(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## Only the tray sizes count; anything else = 0 (not chosen).
static func clean_scale(v: Variant) -> int:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return 0
	var px := int(v)
	return px if px in SIZES else 0
