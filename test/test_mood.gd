extends GutTest
## Mood picker and sulking (design §5.3, plan Phase 5 step 3).

var md: Mood
var m: Meters


func before_each() -> void:
	md = Mood.new()
	m = Meters.new(80.0)


func _all(v: float) -> void:
	for n in Meters.NAMES:
		m.set_meter(n, v)


func test_content_pet_is_not_sulking() -> void:
	_all(50)
	md.update(m)
	assert_false(md.sulking)
	assert_eq(md.pick(m), Mood.Kind.CONTENT)


func test_sulks_at_happiness_15_not_16() -> void:
	_all(16)
	assert_false(md.update(m))
	assert_false(md.sulking)
	_all(15)
	assert_true(md.update(m))  # changed
	assert_true(md.sulking)


func test_sulking_ends_only_at_25() -> void:
	_all(10)
	md.update(m)
	_all(24.9)
	md.update(m)
	assert_true(md.sulking, "still sulking below 25")
	_all(25)
	assert_true(md.update(m))
	assert_false(md.sulking)


func test_pick_order_sulking_tired_playful() -> void:
	_all(50)
	m.set_meter("fun", 70)
	assert_eq(md.pick(m), Mood.Kind.PLAYFUL)
	m.set_meter("energy", 20)
	assert_eq(md.pick(m), Mood.Kind.TIRED, "tired beats playful")
	_all(10)
	md.update(m)
	assert_eq(md.pick(m), Mood.Kind.SULKING, "sulking beats tired")


func test_tired_and_playful_edges() -> void:
	m.set_meter("energy", 20.1)
	assert_false(md.is_tired(m))
	m.set_meter("energy", 20)
	assert_true(md.is_tired(m))
	m.set_meter("fun", 69.9)
	assert_false(md.is_playful(m))
	m.set_meter("fun", 70)
	assert_true(md.is_playful(m))


func test_sulk_in_the_log_ends_after_sulk_seconds() -> void:
	_all(10)
	md.update(m)
	md.start_recovery(m)
	for i in 119:
		md.recover(m, 1.0)
	md.update(m)
	assert_true(md.sulking, "still sulking after 119 s")
	md.recover(m, 1.0)
	md.update(m)
	assert_false(md.sulking, "out after 120 s")
	assert_almost_eq(m.happiness(), 25.0, 0.01)
	assert_almost_eq(m.get_meter("fun"), 25.0, 0.01, "every meter filled evenly")


func test_recover_does_nothing_when_not_sulking() -> void:
	_all(50)
	md.recover(m, 60.0)
	assert_eq(m.get_meter("fun"), 50.0)


func test_cheer_up_ends_sulk_and_fills_to_25() -> void:
	_all(10)
	m.set_meter("fullness", 5)
	md.update(m)
	md.cheer_up(m)
	assert_false(md.sulking)
	assert_almost_eq(m.happiness(), 25.0, 0.01)
	assert_false(md.update(m), "doesn't start sulking again right away")


func test_fill_to_shares_out_when_a_meter_is_full() -> void:
	_all(0)
	m.set_meter("fun", 100)  # Happiness 20; 5 more needed, fun can't take any
	Mood.fill_to(m, 25.0)
	assert_almost_eq(m.happiness(), 25.0, 0.01)
	assert_eq(m.get_meter("fun"), 100.0)
	assert_almost_eq(m.get_meter("energy"), 6.25, 0.01)


func test_cheer_up_leaves_higher_meters_alone() -> void:
	_all(10)
	md.update(m)
	_all(30)  # (raised some other way) already above 25
	md.cheer_up(m)
	assert_eq(m.get_meter("fun"), 30.0)


func test_reads_tuning_and_keeps_end_above_start() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mood", "sulk_start", 30.0)
	cfg.set_value("mood", "sulk_end", 20.0)
	cfg.set_value("mood", "sulk_seconds", 60.0)
	cfg.set_value("mood", "playful_fun", 60.0)
	cfg.set_value("tired", "energy", 25.0)
	var t := Mood.from_tuning(cfg)
	assert_eq(t.sulk_start, 30.0)
	assert_eq(t.sulk_end, 30.0)
	assert_eq(t.sulk_seconds, 60.0)
	assert_eq(t.playful_fun, 60.0)
	assert_eq(t.tired_energy, 25.0)


func test_hides_only_while_content_or_playful() -> void:
	_all(50)
	md.update(m)
	assert_true(md.can_hide(m), "content")
	m.set_meter("fun", 90)
	assert_true(md.can_hide(m), "playful")
	m.set_meter("energy", 20)
	assert_false(md.can_hide(m), "tired")
	_all(10)
	md.update(m)
	assert_false(md.can_hide(m), "sulking")
