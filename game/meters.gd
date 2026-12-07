class_name Meters
extends RefCounted
## The pet's five care meters (0-100, 100 = good) and Happiness, their average
## (design §5.1). Pure math with no nodes, so it's unit tested (test/test_meters.gd).

const NAMES: Array[String] = ["fullness", "energy", "cleanliness", "fun", "affection"]

enum Mode { OPEN, ASLEEP, AWAY }

var values := {}  # meter name -> float
var decay := {}   # meter name -> drop per hour while the app is open
var away_factor := 0.25
var away_floor := 10.0
var sleep_energy_gain := 400.0
var sleep_factor := 0.5
var start_value := 80.0


func _init(start := 80.0) -> void:
	start_value = start
	for n in NAMES:
		values[n] = start
		decay[n] = 0.0


static func from_tuning(cfg: ConfigFile) -> Meters:
	var m := Meters.new(float(cfg.get_value("meters", "start_value", 80.0)))
	for n in NAMES:
		m.decay[n] = float(cfg.get_value("meters", n + "_decay", 0.0))
	m.away_factor = float(cfg.get_value("meters", "away_factor", m.away_factor))
	m.away_floor = float(cfg.get_value("meters", "away_floor", m.away_floor))
	m.sleep_energy_gain = float(cfg.get_value("meters", "sleep_energy_gain", m.sleep_energy_gain))
	m.sleep_factor = float(cfg.get_value("meters", "sleep_factor", m.sleep_factor))
	return m


func get_meter(n: String) -> float:
	return float(values[n])


func set_meter(n: String, v: float) -> void:
	values[n] = clampf(v, 0.0, 100.0)


## Overall mood: the average of the other five.
func happiness() -> float:
	var total := 0.0
	for n in NAMES:
		total += float(values[n])
	return total / NAMES.size()


## Every meter back to the start value (new pet).
func reset() -> void:
	for n in NAMES:
		values[n] = start_value


## Moves time forward by `hours`:
## OPEN   - each meter drops at its rate.
## ASLEEP - Energy rises; the others drop at sleep_factor of their rate.
## AWAY   - drops at away_factor of the rate, but never pushes a meter below
##          away_floor (a meter already below the floor stays where it is).
func tick(hours: float, mode: Mode) -> void:
	if hours <= 0.0:
		return
	for n in NAMES:
		var v := float(values[n])
		var rate := float(decay[n])
		match mode:
			Mode.OPEN:
				v -= rate * hours
			Mode.ASLEEP:
				if n == "energy":
					v += sleep_energy_gain * hours
				else:
					v -= rate * sleep_factor * hours
			Mode.AWAY:
				var lowest := minf(v, away_floor)
				v = maxf(v - rate * away_factor * hours, lowest)
		values[n] = clampf(v, 0.0, 100.0)


func to_dict() -> Dictionary:
	return values.duplicate()


## Reads meters from a save; missing or bad entries keep their current value.
func load_dict(d: Dictionary) -> void:
	for n in NAMES:
		var v: Variant = d.get(n)
		if v is float or v is int:
			set_meter(n, float(v))
