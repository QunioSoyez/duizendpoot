extends GutTest
## App settings file (design §9 Round 8 P3).

const PATH := "user://test_settings.cfg"


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_missing_file_gives_defaults() -> void:
	var s := Settings.new(PATH)
	s.load_file()
	assert_eq(s.pet_scale, 0)
	assert_false(s.sound_on)
	assert_true(s.chase_on)
	assert_false(s.first_run_done)
	assert_eq(s.scale_or(2), 2)


func test_saved_values_come_back() -> void:
	var s := Settings.new(PATH)
	s.pet_scale = 3
	s.sound_on = true
	s.chase_on = false
	s.first_run_done = true
	assert_true(s.save_file())
	var t := Settings.new(PATH)
	t.load_file()
	assert_eq(t.pet_scale, 3)
	assert_true(t.sound_on)
	assert_false(t.chase_on)
	assert_true(t.first_run_done)
	assert_eq(t.scale_or(2), 3)


func test_bad_values_fall_back() -> void:
	var cf := ConfigFile.new()
	cf.set_value("pet", "scale", 5)
	cf.set_value("sound", "on", "yes")
	cf.set_value("pet", "chase", "nope")
	cf.save(PATH)
	var s := Settings.new(PATH)
	s.load_file()
	assert_eq(s.pet_scale, 0, "only 2 or 3")
	assert_false(s.sound_on, "only a real true turns sound on")
	assert_true(s.chase_on, "only a real false turns chasing off")
	assert_eq(Settings.clean_scale("3"), 0)
	assert_eq(Settings.clean_scale(2), 2)
