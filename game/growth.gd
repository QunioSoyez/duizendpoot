class_name Growth
extends RefCounted
## Phase 6 numbers (design §5.4): passive XP, segments lost to neglect while away,
## and per-form tweaks (speed, abilities hook). Pure math, tested in test/test_growth.gd.

var passive_per_hour := 10.0
var passive_min_happiness := 50.0
var grace_hours := 72.0
var hours_per_segment := 24.0
var form_speed: Array[float] = [1.0, 1.1, 1.2]
var form_abilities: Array = [[], [], []]


static func from_tuning(cfg: ConfigFile) -> Growth:
	var g := Growth.new()
	g.passive_per_hour = float(cfg.get_value("xp", "passive_per_hour", g.passive_per_hour))
	g.passive_min_happiness = float(cfg.get_value("xp", "passive_min_happiness",
		g.passive_min_happiness))
	g.grace_hours = float(cfg.get_value("neglect", "grace_hours", g.grace_hours))
	g.hours_per_segment = float(cfg.get_value("neglect", "hours_per_segment", g.hours_per_segment))
	if cfg.has_section_key("form", "speed"):
		g.form_speed.clear()
		for v in cfg.get_value("form", "speed"):
			g.form_speed.append(float(v))
	if cfg.has_section_key("form", "abilities"):
		g.form_abilities = cfg.get_value("form", "abilities")
	return g


## Passive XP earned over this many open hours (awake or asleep) at this Happiness.
## Can be a fraction; the caller adds it up.
func passive_xp(hours: float, happiness: float) -> float:
	if hours <= 0.0 or happiness < passive_min_happiness:
		return 0.0
	return passive_per_hour * hours


## Segments lost for one absence: grace_hours free, then 1 per full hours_per_segment.
func segments_lost(away_hours: float) -> int:
	if hours_per_segment <= 0.0:
		return 0
	return maxi(0, floori((away_hours - grace_hours) / hours_per_segment))


## Walk/chase speed multiplier for a form (1.0 if the list is short).
func speed_of(form: int) -> float:
	if form < 0 or form >= form_speed.size():
		return 1.0
	return form_speed[form]


## Abilities a form unlocks (hook for later; empty in v1).
func abilities_of(form: int) -> Array:
	if form < 0 or form >= form_abilities.size() or not form_abilities[form] is Array:
		return []
	return form_abilities[form]
