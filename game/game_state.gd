class_name GameState
extends Node
## Owns the pet's saved state (name, XP, meters). Runs the meter clock, catches
## up the time spent away when the app starts (or after the PC slept), and saves
## every autosave_seconds and on quit (design §4, §5).

signal xp_changed(xp: int)
signal meters_changed
## A care action was done (Feed, Pet, Clean, Play) and earned this much XP.
signal cared(action: String, xp_gained: int)
## Started or stopped sulking (Happiness <= 15 starts it, >= 25 ends it).
signal sulking_changed(on: bool)

var pet_name := "Duizendpoot"
var xp := 0
var meters: Meters
var mood: Mood
var xp_math: XpMath
var care: Care
var store: SaveStore
var time_scale := 1.0      # debug panel: 1x / 10x / 100x
var asleep := false        # set by the Sleep interaction (Phase 4)
var toolbar_open := true   # care toolbar expanded (saved)
var last_away_hours := 0.0

var _autosave := 60.0
var _gap_seconds := 120.0
var _away_cap := 720.0
var _save_timer := 0.0
var _emit_timer := 0.0
var _last_unix := 0.0


## Call before add_child: reads tuning, loads the save and catches up away time.
func setup(cfg: ConfigFile, save_path := "user://save.json") -> void:
	meters = Meters.from_tuning(cfg)
	mood = Mood.from_tuning(cfg)
	xp_math = XpMath.from_tuning(cfg)
	care = Care.from_tuning(cfg)
	store = SaveStore.new(save_path)
	_autosave = float(cfg.get_value("save", "autosave_seconds", _autosave))
	_gap_seconds = float(cfg.get_value("meters", "gap_seconds", _gap_seconds))
	_away_cap = float(cfg.get_value("meters", "away_cap_hours", _away_cap))
	_load()


func _load() -> void:
	var now := Time.get_unix_time_from_system()
	_last_unix = now
	var d := store.read()
	if d.is_empty():
		print("No save found: a new pet hatches. Save file: ",
			ProjectSettings.globalize_path(store.path))
		save_now()
		return
	pet_name = str(d.get("name", pet_name))
	xp = xp_math.clamp_xp(int(d.get("xp", 0)))
	var m: Variant = d.get("meters", {})
	if m is Dictionary:
		meters.load_dict(m)
	toolbar_open = bool(d.get("toolbar_open", true))
	var c: Variant = d.get("care", {})
	if c is Dictionary:
		care.load_dict(c)
	var saved_at := float(d.get("saved_at", now))
	print("Save loaded: %s, XP %d (form %d, segment %d)." % [pet_name, xp, form(), segments()])
	catch_up(now - saved_at)


## Applies time spent away (seconds) at the slower "away" rate.
func catch_up(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var hours := minf(seconds / 3600.0, _away_cap)
	meters.tick(hours, Meters.Mode.AWAY)
	last_away_hours = hours
	print("Away for %.2f h: meters caught up (Happiness %.0f)." % [hours, meters.happiness()])
	meters_changed.emit()
	_check_mood()


func _process(delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	var gap := now - _last_unix
	_last_unix = now
	if gap > _gap_seconds:
		catch_up(gap)  # the app wasn't running (e.g. PC asleep); skip this frame's delta
	else:
		var mode := Meters.Mode.ASLEEP if asleep else Meters.Mode.OPEN
		meters.tick(delta * time_scale / 3600.0, mode)
		_check_mood()
	_emit_timer += delta
	if _emit_timer >= 0.25:
		_emit_timer = 0.0
		meters_changed.emit()
	_save_timer += delta
	if _save_timer >= _autosave:
		save_now()


func _exit_tree() -> void:
	save_now()


func save_now() -> void:
	_save_timer = 0.0
	store.write({
		"name": pet_name,
		"xp": xp,
		"meters": meters.to_dict(),
		"care": care.to_dict(),
		"toolbar_open": toolbar_open,
		"saved_at": Time.get_unix_time_from_system(),
	})


func form() -> int:
	return xp_math.form_of(xp)


func segments() -> int:
	return xp_math.segments_of(xp)


func set_xp(value: int) -> void:
	var v := xp_math.clamp_xp(value)
	if v == xp:
		return
	var old_form := form()
	xp = v
	if form() != old_form:
		print("Form %d -> %d (XP %d)" % [old_form, form(), xp])
	xp_changed.emit(xp)
	meters_changed.emit()


## Care action clock: real seconds since the app started (cooldowns ignore the
## debug time speed, so 100x doesn't skip them).
func care_now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Does a care action if it's off cooldown: meters change, XP is added (daily
## cap applies; none while sulking). Returns false if it was on cooldown.
func do_care(action: String) -> bool:
	var gained := care.apply(action, meters, care_now(), Time.get_date_string_from_system(),
		not mood.sulking)
	if gained < 0:
		return false
	print("Care: %s (+%d XP, %d/%d today%s)" % [action, gained, care.xp_today,
		care.daily_xp_cap, "; sulking, no XP" if mood.sulking else ""])
	if gained > 0:
		set_xp(xp + gained)
	meters_changed.emit()
	cared.emit(action, gained)
	return true


## Starts or ends sulking from Happiness (Mood.update).
func _check_mood() -> void:
	if mood.update(meters):
		print("Mood: %s (Happiness %.1f)" % ["sulking" if mood.sulking else "stopped sulking",
			meters.happiness()])
		sulking_changed.emit(mood.sulking)


## Food or the ball offered while it sulks: sulk's over, meters filled up to
## Happiness [mood] sulk_end.
func cheer_up() -> void:
	if not mood.sulking:
		return
	mood.cheer_up(meters)
	print("Mood: cheered up by a treat (Happiness %.1f)" % meters.happiness())
	meters_changed.emit()
	sulking_changed.emit(false)


func set_meter(n: String, value: float) -> void:
	meters.set_meter(n, value)
	meters_changed.emit()


## Debug: a brand-new pet (XP 0, meters at the start value).
func reset_pet() -> void:
	meters.reset()
	mood.reset()
	set_xp(0)
	meters_changed.emit()
	save_now()
