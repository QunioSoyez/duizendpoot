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
## Reached an evolve point (on = true) or evolved / lost it (false). Design §5.5.
signal evolve_ready_changed(on: bool)
## Time away cost segments (design §5.4). info = pending_neglect.
signal neglected(info: Dictionary)

const NAME_MAX := 16  # fits the meters panel and the banners

var pet_name := "Duizendpoot"
var xp := 0
var meters: Meters
var mood: Mood
var xp_math: XpMath
var care: Care
var growth: Growth
## XP stopped at an evolve point (1000 / 2500): shown as the old form at full
## length until the evolution plays. Saved (design §5.5).
var evolve_ready := false
## Last neglect loss, for the sad event on return (Phase 6 step 6 plays it, then clears it):
## {"lost", "from_form", "from_segments", "to_form", "to_segments", "away_hours"}.
var pending_neglect := {}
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
var _passive_acc := 0.0    # passive XP not yet added (fractions)


## Call before add_child: reads tuning, loads the save and catches up away time.
func setup(cfg: ConfigFile, save_path := "user://save.json") -> void:
	meters = Meters.from_tuning(cfg)
	mood = Mood.from_tuning(cfg)
	xp_math = XpMath.from_tuning(cfg)
	care = Care.from_tuning(cfg)
	growth = Growth.from_tuning(cfg)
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
	evolve_ready = bool(d.get("evolve_ready", false)) and xp_math.is_evolve_point(xp)
	var m: Variant = d.get("meters", {})
	if m is Dictionary:
		meters.load_dict(m)
	toolbar_open = bool(d.get("toolbar_open", true))
	var c: Variant = d.get("care", {})
	if c is Dictionary:
		care.load_dict(c)
	var saved_at := float(d.get("saved_at", now))
	print("Save loaded: %s, XP %d (form %d, segment %d%s)." % [pet_name, xp, form(), segments(),
		", evolve-ready" if evolve_ready else ""])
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
	_neglect(hours)


## Long absence: segments lost (design §5.4); kept in pending_neglect for the sad event.
func _neglect(hours: float) -> void:
	var n := growth.segments_lost(hours)
	if n <= 0:
		return
	var from_form := form()
	var from_segs := segments()
	var lost := lose_segments(n)
	if lost <= 0:
		return
	pending_neglect = {"lost": lost, "from_form": from_form, "from_segments": from_segs,
		"to_form": form(), "to_segments": segments(), "away_hours": hours}
	print("Neglect: away %.1f h, lost %d segment(s): form %d %d -> form %d %d (XP %d)" % [
		hours, lost, from_form, from_segs, form(), segments(), xp])
	neglected.emit(pending_neglect)


func _process(delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	var gap := now - _last_unix
	_last_unix = now
	if gap > _gap_seconds:
		catch_up(gap)  # the app wasn't running (e.g. PC asleep); skip this frame's delta
	else:
		var mode := Meters.Mode.ASLEEP if asleep else Meters.Mode.OPEN
		var hours := delta * time_scale / 3600.0
		meters.tick(hours, mode)
		_check_mood()
		_passive(hours)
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
		"evolve_ready": evolve_ready,
		"meters": meters.to_dict(),
		"care": care.to_dict(),
		"toolbar_open": toolbar_open,
		"saved_at": Time.get_unix_time_from_system(),
	})


## The form shown. While evolve-ready it's still the old form (design §5.5).
func form() -> int:
	if evolve_ready:
		return maxi(0, xp_math.form_of(xp) - 1)
	return xp_math.form_of(xp)


## Grown segments shown. While evolve-ready: the old form at full length.
func segments() -> int:
	if evolve_ready:
		return xp_math.segments_per_form[form()]
	return xp_math.segments_of(xp)


## Debug: sets XP directly (clears evolve-ready; the form follows XP).
func set_xp(value: int) -> void:
	_apply_xp(value, false)


## Earned XP (care, passive). Nothing while evolve-ready; stops at the next evolve
## point and becomes evolve-ready there. Returns the XP actually added.
func gain_xp(amount: int) -> int:
	if evolve_ready or amount <= 0:
		return 0
	var old := xp
	var to := xp_math.gain(xp, amount)
	_apply_xp(to, to > old and xp_math.is_evolve_point(to))
	return xp - old


## Evolution reveal (design §5.5): the new form starts its base body; XP counts again.
func evolve() -> void:
	if not evolve_ready:
		return
	_apply_xp(xp, false)
	save_now()


## Debug "Evolve ready": XP to the next evolve point, ready (nothing in the last form).
func make_evolve_ready() -> void:
	if evolve_ready:
		return
	var e := xp_math.next_evolve_point(xp)
	if e >= 0:
		_apply_xp(e, true)


## Debug + segment: like earning that segment (the 10th makes it evolve-ready);
## while ready it evolves.
func plus_segment() -> void:
	if evolve_ready:
		evolve()
		return
	var to := xp_math.plus_segment(xp)
	_apply_xp(to, to > xp and xp_math.is_evolve_point(to))


## Neglect / debug − segment: loses up to n segments (de-evolving when a form runs
## out; evolve-ready is cleared). Returns how many were lost.
func lose_segments(n: int) -> int:
	var v := xp
	var lost := 0
	for i in n:
		var nv := xp_math.lose_segment(v)
		if nv == v:
			break
		v = nv
		lost += 1
	if lost > 0:
		_apply_xp(v, false)
	return lost


func _apply_xp(value: int, ready: bool) -> void:
	var v := xp_math.clamp_xp(value)
	if v == xp and ready == evolve_ready:
		return
	var old_form := form()
	var ready_changed := ready != evolve_ready
	xp = v
	evolve_ready = ready
	if form() != old_form:
		print("Form %d -> %d (XP %d)" % [old_form, form(), xp])
	if ready_changed:
		print("Evolve-ready: %s (XP %d)" % [ready, xp])
		evolve_ready_changed.emit(ready)
	xp_changed.emit(xp)
	meters_changed.emit()


## Passive XP while open (awake or asleep), added in whole points.
func _passive(hours: float) -> void:
	if evolve_ready or xp_math.is_fully_grown(xp):
		_passive_acc = 0.0
		return
	_passive_acc += growth.passive_xp(hours, meters.happiness())
	if _passive_acc >= 1.0:
		var n := int(_passive_acc)
		_passive_acc -= n
		gain_xp(n)


## Care action clock: real seconds since the app started (cooldowns ignore the
## debug time speed, so 100x doesn't skip them).
func care_now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Does a care action if it's off cooldown: meters change, XP is added (daily
## cap applies; none while sulking or evolve-ready, and then the cap isn't used up).
## Returns false if it was on cooldown.
func do_care(action: String) -> bool:
	var gained := care.apply(action, meters, care_now(), Time.get_date_string_from_system(),
		not mood.sulking and not evolve_ready)
	if gained < 0:
		return false
	if gained > 0:
		var added := gain_xp(gained)
		care.xp_today -= gained - added  # XP cut off at an evolve point doesn't count
		gained = added
	print("Care: %s (+%d XP, %d/%d today%s)" % [action, gained, care.xp_today,
		care.daily_xp_cap, "; sulking, no XP" if mood.sulking else
		("; evolve-ready, no XP" if evolve_ready else "")])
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


## A typed name, cleaned up: spaces trimmed, at most NAME_MAX characters,
## blank keeps the old name.
static func clean_name(text: String, old: String) -> String:
	var t := text.strip_edges()
	if t.is_empty():
		return old
	return t.left(NAME_MAX).strip_edges()


## Tray Rename: saved right away; the meters panel shows it.
func rename(text: String) -> void:
	var n := clean_name(text, pet_name)
	if n == pet_name:
		return
	print("Renamed: %s -> %s" % [pet_name, n])
	pet_name = n
	save_now()
	meters_changed.emit()


## Debug: a brand-new pet (XP 0, meters at the start value).
func reset_pet() -> void:
	meters.reset()
	mood.reset()
	pending_neglect = {}
	_passive_acc = 0.0
	set_xp(0)
	meters_changed.emit()
	save_now()
