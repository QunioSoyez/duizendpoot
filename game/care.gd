class_name Care
extends RefCounted
## Care actions (design §5.2): what Feed, Pet, Clean and Play do to the meters,
## the XP they earn, their cooldowns, and the daily cap on action XP.
## Sleep isn't here: it's a mode (GameState.asleep), not a one-shot action.
## Pure math with no nodes, so it's unit tested (test/test_care.gd).
## Times are plain seconds from any steady clock the caller picks.

const ACTIONS: Array[String] = ["feed", "pet", "clean", "play"]

## action -> {"meters": {name: change}, "xp": int, "cooldown": seconds}
var actions := {}
var daily_xp_cap := 400
var xp_today := 0
var day := ""          # the date xp_today belongs to ("YYYY-MM-DD", local time)

var _ready_at := {}    # action -> time it can be done again


func _init() -> void:
	# Starting values from design §5.2; tuning.cfg overrides them.
	# Feed and Clean refill their meter (+100; meters stop at 100).
	actions = {
		"feed": {"meters": {"fullness": 100.0, "energy": 5.0, "affection": 3.0}, "xp": 10, "cooldown": 60.0},
		"pet": {"meters": {"affection": 10.0, "fun": 5.0}, "xp": 5, "cooldown": 20.0},
		"clean": {"meters": {"cleanliness": 100.0, "affection": 2.0}, "xp": 10, "cooldown": 60.0},
		"play": {"meters": {"fun": 30.0, "affection": 5.0, "energy": -10.0, "cleanliness": -5.0},
			"xp": 15, "cooldown": 30.0},
	}


## Reads [care] from tuning.cfg. Each action is one line, e.g.
## feed={"fullness": 30, "energy": 5, "affection": 3, "xp": 10, "cooldown": 60}
static func from_tuning(cfg: ConfigFile) -> Care:
	var c := Care.new()
	c.daily_xp_cap = int(cfg.get_value("care", "daily_xp_cap", c.daily_xp_cap))
	for a in ACTIONS:
		if not cfg.has_section_key("care", a):
			continue
		var d: Variant = cfg.get_value("care", a)
		if d is Dictionary:
			c.actions[a] = Care.parse_action(d)
	return c


## Splits one tuning line into meter changes, XP and cooldown.
static func parse_action(d: Dictionary) -> Dictionary:
	var out := {"meters": {}, "xp": int(d.get("xp", 0)), "cooldown": float(d.get("cooldown", 0.0))}
	for k in d:
		if Meters.NAMES.has(str(k)):
			out["meters"][str(k)] = float(d[k])
	return out


func is_ready(action: String, now: float) -> bool:
	return cooldown_left(action, now) <= 0.0


## Seconds until the action can be done again (0 = ready).
func cooldown_left(action: String, now: float) -> float:
	return maxf(0.0, float(_ready_at.get(action, -INF)) - now)


## Share of the cooldown still to go (1 = just used, 0 = ready); for the toolbar.
func cooldown_fraction(action: String, now: float) -> float:
	var cd := float(actions[action]["cooldown"])
	if cd <= 0.0:
		return 0.0
	return clampf(cooldown_left(action, now) / cd, 0.0, 1.0)


## Does the action: changes the meters, starts its cooldown and returns the XP
## earned (after the daily cap). Returns -1 and changes nothing if it's on
## cooldown. `today` is the local date; a new date resets the daily XP count.
## earn_xp false (sulking, design §5.3): meters still change but no XP is earned.
func apply(action: String, meters: Meters, now: float, today: String, earn_xp := true) -> int:
	if not actions.has(action) or not is_ready(action, now):
		return -1
	var a: Dictionary = actions[action]
	for n in a["meters"]:
		meters.set_meter(n, meters.get_meter(n) + float(a["meters"][n]))
	_ready_at[action] = now + float(a["cooldown"])
	roll_day(today)
	if not earn_xp:
		return 0
	var xp := clampi(int(a["xp"]), 0, maxi(0, daily_xp_cap - xp_today))
	xp_today += xp
	return xp


## Starts a new day's count when the date changes.
func roll_day(today: String) -> void:
	if today != day:
		day = today
		xp_today = 0


func to_dict() -> Dictionary:
	return {"xp_today": xp_today, "day": day}


func load_dict(d: Dictionary) -> void:
	xp_today = maxi(0, int(d.get("xp_today", 0)))
	day = str(d.get("day", ""))
