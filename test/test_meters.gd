extends GutTest
## Meter math (design §5.1). Run all tests from the repo root:
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://test -gexit

var m: Meters


func before_each() -> void:
	m = Meters.new(80.0)
	m.decay = {"fullness": 8.0, "energy": 5.0, "cleanliness": 3.0, "fun": 10.0, "affection": 2.0}


func test_new_pet_starts_at_start_value() -> void:
	for n in Meters.NAMES:
		assert_eq(m.get_meter(n), 80.0, n)


func test_one_hour_open_drops_each_meter_by_its_rate() -> void:
	m.tick(1.0, Meters.Mode.OPEN)
	assert_almost_eq(m.get_meter("fullness"), 72.0, 0.001)
	assert_almost_eq(m.get_meter("energy"), 75.0, 0.001)
	assert_almost_eq(m.get_meter("cleanliness"), 77.0, 0.001)
	assert_almost_eq(m.get_meter("fun"), 70.0, 0.001)
	assert_almost_eq(m.get_meter("affection"), 78.0, 0.001)


func test_happiness_is_average_of_the_five() -> void:
	m.set_meter("fullness", 100)
	m.set_meter("energy", 50)
	m.set_meter("cleanliness", 0)
	m.set_meter("fun", 25)
	m.set_meter("affection", 75)
	assert_almost_eq(m.happiness(), 50.0, 0.001)


func test_meters_stay_between_0_and_100() -> void:
	m.tick(100.0, Meters.Mode.OPEN)
	assert_eq(m.get_meter("fun"), 0.0)
	m.set_meter("energy", 150)
	assert_eq(m.get_meter("energy"), 100.0)
	m.set_meter("energy", -5)
	assert_eq(m.get_meter("energy"), 0.0)


func test_away_drops_at_a_quarter_rate() -> void:
	m.tick(4.0, Meters.Mode.AWAY)
	assert_almost_eq(m.get_meter("fullness"), 72.0, 0.001)  # 80 - 8 * 0.25 * 4
	assert_almost_eq(m.get_meter("fun"), 70.0, 0.001)       # 80 - 10 * 0.25 * 4


func test_away_never_goes_below_floor() -> void:
	m.tick(1000.0, Meters.Mode.AWAY)
	for n in Meters.NAMES:
		assert_eq(m.get_meter(n), 10.0, n)


func test_away_leaves_a_meter_already_below_floor_alone() -> void:
	m.set_meter("fun", 5)
	m.tick(10.0, Meters.Mode.AWAY)
	assert_eq(m.get_meter("fun"), 5.0)


func test_asleep_raises_energy_and_halves_other_drops() -> void:
	m.set_meter("energy", 20)
	m.tick(0.1, Meters.Mode.ASLEEP)  # 6 minutes
	assert_almost_eq(m.get_meter("energy"), 60.0, 0.001)    # +400/hr * 0.1 h
	assert_almost_eq(m.get_meter("fullness"), 79.6, 0.001)  # 80 - 8 * 0.5 * 0.1


func test_zero_or_negative_time_changes_nothing() -> void:
	m.tick(0.0, Meters.Mode.OPEN)
	m.tick(-3.0, Meters.Mode.OPEN)
	assert_eq(m.get_meter("fullness"), 80.0)


func test_dict_round_trip_and_bad_entries_ignored() -> void:
	m.set_meter("fun", 33)
	var other := Meters.new(50.0)
	other.load_dict(m.to_dict())
	assert_eq(other.get_meter("fun"), 33.0)
	other.load_dict({"fun": "lots", "energy": 12})
	assert_eq(other.get_meter("fun"), 33.0)
	assert_eq(other.get_meter("energy"), 12.0)


func test_reads_rates_from_tuning_file() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://tuning.cfg"), OK)
	var t := Meters.from_tuning(cfg)
	assert_eq(t.decay["fullness"], 8.0)
	assert_eq(t.away_factor, 0.25)
	assert_eq(t.away_floor, 10.0)
