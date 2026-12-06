extends GutTest
## Save file (SaveStore) and away catch-up on start (GameState).

const DIR := "user://gut_test"
const PATH := DIR + "/save.json"


func before_each() -> void:
	_clean()


func after_all() -> void:
	_clean()


func _clean() -> void:
	for f in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func test_no_save_reads_empty() -> void:
	assert_eq(SaveStore.new(PATH).read(), {})


func test_write_then_read() -> void:
	var s := SaveStore.new(PATH)
	assert_true(s.write({"name": "Pootje", "xp": 340}))
	var d := s.read()
	assert_eq(d["name"], "Pootje")
	assert_eq(int(d["xp"]), 340)
	assert_eq(int(d["version"]), SaveStore.VERSION)


func test_second_write_keeps_backup() -> void:
	var s := SaveStore.new(PATH)
	s.write({"xp": 1})
	s.write({"xp": 2})
	assert_true(FileAccess.file_exists(PATH + ".bak"))
	assert_false(FileAccess.file_exists(PATH + ".tmp"))
	assert_eq(int(s.read()["xp"]), 2)


func test_broken_save_falls_back_to_backup() -> void:
	var s := SaveStore.new(PATH)
	s.write({"xp": 1})
	s.write({"xp": 2})
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	assert_eq(int(s.read()["xp"]), 1)


func _tuning() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load("res://tuning.cfg")
	return cfg


func test_new_pet_when_no_save() -> void:
	var gs := GameState.new()
	gs.setup(_tuning(), PATH)
	assert_eq(gs.xp, 0)
	assert_eq(gs.meters.get_meter("fun"), 80.0)
	assert_true(FileAccess.file_exists(PATH), "new pet is saved right away")
	gs.free()


func test_time_away_is_caught_up_on_start() -> void:
	var meters := {"fullness": 80, "energy": 80, "cleanliness": 80, "fun": 80, "affection": 80}
	SaveStore.new(PATH).write({"name": "Pootje", "xp": 1150, "meters": meters,
		"saved_at": Time.get_unix_time_from_system() - 4 * 3600})
	var gs := GameState.new()
	gs.setup(_tuning(), PATH)
	assert_eq(gs.pet_name, "Pootje")
	assert_eq(gs.form(), 1)
	assert_eq(gs.segments(), 1)
	assert_almost_eq(gs.last_away_hours, 4.0, 0.01)
	assert_almost_eq(gs.meters.get_meter("fun"), 70.0, 0.1)       # 80 - 10 * 0.25 * 4
	assert_almost_eq(gs.meters.get_meter("fullness"), 72.0, 0.1)  # 80 - 8 * 0.25 * 4
	gs.free()


func test_long_time_away_stops_at_floor() -> void:
	SaveStore.new(PATH).write({"xp": 0, "meters": {"fun": 80},
		"saved_at": Time.get_unix_time_from_system() - 7 * 24 * 3600})
	var gs := GameState.new()
	gs.setup(_tuning(), PATH)
	assert_eq(gs.meters.get_meter("fun"), 10.0)
	gs.free()
