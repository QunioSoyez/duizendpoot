extends GutTest
## Care actions (design §5.2): meter changes, XP, cooldowns, daily XP cap.

var c: Care
var m: Meters


func before_each() -> void:
	c = Care.new()
	m = Meters.new(50.0)


func test_feed_changes_meters_and_gives_xp() -> void:
	var xp := c.apply("feed", m, 0.0, "2026-12-06")
	assert_eq(xp, 10)
	assert_almost_eq(m.get_meter("fullness"), 100.0, 0.001)
	assert_almost_eq(m.get_meter("energy"), 55.0, 0.001)
	assert_almost_eq(m.get_meter("affection"), 53.0, 0.001)
	assert_almost_eq(m.get_meter("fun"), 50.0, 0.001)


func test_play_can_lower_meters() -> void:
	c.apply("play", m, 0.0, "2026-12-06")
	assert_almost_eq(m.get_meter("fun"), 80.0, 0.001)
	assert_almost_eq(m.get_meter("energy"), 40.0, 0.001)
	assert_almost_eq(m.get_meter("cleanliness"), 45.0, 0.001)


func test_feed_and_clean_refill_from_any_level() -> void:
	m.set_meter("fullness", 10)
	m.set_meter("cleanliness", 3)
	c.apply("feed", m, 0.0, "2026-12-06")
	c.apply("clean", m, 0.0, "2026-12-06")
	assert_eq(m.get_meter("fullness"), 100.0)
	assert_eq(m.get_meter("cleanliness"), 100.0)


func test_cooldown_blocks_and_changes_nothing() -> void:
	c.apply("feed", m, 0.0, "2026-12-06")
	var before := m.get_meter("fullness")
	assert_false(c.is_ready("feed", 30.0))
	assert_eq(c.apply("feed", m, 30.0, "2026-12-06"), -1)
	assert_eq(m.get_meter("fullness"), before)
	assert_almost_eq(c.cooldown_left("feed", 30.0), 30.0, 0.001)
	assert_almost_eq(c.cooldown_fraction("feed", 30.0), 0.5, 0.001)
	assert_true(c.is_ready("feed", 60.0))


func test_cooldowns_are_per_action() -> void:
	c.apply("feed", m, 0.0, "2026-12-06")
	assert_true(c.is_ready("pet", 1.0))
	assert_eq(c.apply("pet", m, 1.0, "2026-12-06"), 5)


func test_daily_cap_limits_xp_but_not_meters() -> void:
	c.daily_xp_cap = 22
	assert_eq(c.apply("feed", m, 0.0, "2026-12-06"), 10)
	assert_eq(c.apply("clean", m, 0.0, "2026-12-06"), 10)
	assert_eq(c.apply("play", m, 0.0, "2026-12-06"), 2)   # only 2 left today
	assert_eq(c.apply("pet", m, 0.0, "2026-12-06"), 0)    # cap reached
	assert_almost_eq(m.get_meter("affection"), 50.0 + 3 + 2 + 5 + 10, 0.001)


func test_new_day_resets_daily_xp() -> void:
	c.daily_xp_cap = 10
	c.apply("feed", m, 0.0, "2026-12-06")
	assert_eq(c.apply("pet", m, 0.0, "2026-12-06"), 0)
	assert_eq(c.apply("clean", m, 0.0, "2026-12-07"), 10)
	assert_eq(c.xp_today, 10)


func test_save_round_trip() -> void:
	c.apply("feed", m, 0.0, "2026-12-06")
	var c2 := Care.new()
	c2.load_dict(c.to_dict())
	assert_eq(c2.xp_today, 10)
	assert_eq(c2.day, "2026-12-06")


func test_tuning_line_overrides_defaults() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("care", "daily_xp_cap", 99)
	cfg.set_value("care", "pet", {"affection": 1, "xp": 2, "cooldown": 3, "bogus": 7})
	var t := Care.from_tuning(cfg)
	assert_eq(t.daily_xp_cap, 99)
	assert_eq(t.actions["pet"]["xp"], 2)
	assert_eq(t.actions["pet"]["cooldown"], 3.0)
	assert_eq(t.actions["pet"]["meters"], {"affection": 1.0})
	assert_eq(t.actions["feed"]["xp"], 10)  # untouched actions keep defaults


func test_sulking_changes_meters_but_earns_no_xp() -> void:
	var xp := c.apply("feed", m, 0.0, "2026-12-06", false)
	assert_eq(xp, 0)
	assert_almost_eq(m.get_meter("fullness"), 100.0, 0.001)
	assert_eq(c.xp_today, 0, "doesn't use up the daily cap")
	assert_false(c.is_ready("feed", 1.0), "cooldown still starts")
