extends GutTest
## Phase 6 (design §5.4, §5.5): passive XP, neglect while away, evolve-ready in GameState.

const DIR := "user://gut_test"
const PATH := DIR + "/growth_save.json"

var g: Growth


func before_each() -> void:
	g = Growth.new()
	_clean()


func after_all() -> void:
	_clean()


func _clean() -> void:
	for f in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _tuning() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load("res://tuning.cfg")
	return cfg


## A GameState loaded from a save written `away_hours` ago.
func _state(xp: int, away_hours := 0.0, extra := {}) -> GameState:
	var d := {"xp": xp, "saved_at": Time.get_unix_time_from_system() - away_hours * 3600.0}
	d.merge(extra, true)
	SaveStore.new(PATH).write(d)
	var gs := GameState.new()
	gs.setup(_tuning(), PATH)
	return gs


# ---------------------------------------------------------------- Growth (pure)

func test_passive_xp_needs_happiness_50() -> void:
	assert_almost_eq(g.passive_xp(1.0, 50.0), 10.0, 0.001)
	assert_almost_eq(g.passive_xp(0.5, 80.0), 5.0, 0.001)
	assert_eq(g.passive_xp(1.0, 49.9), 0.0)


func test_segments_lost_after_three_free_days() -> void:
	# [away hours, segments lost]
	for c in [[0.0, 0], [71.9, 0], [72.0, 0], [95.9, 0], [96.0, 1], [119.0, 1],
			[120.0, 2], [24.0 * 7, 4], [720.0, 27]]:
		assert_eq(g.segments_lost(c[0]), c[1], "away %.1f h" % c[0])


func test_form_speed_and_abilities_hook() -> void:
	assert_eq(g.speed_of(0), 1.0)
	assert_almost_eq(g.speed_of(2), 1.2, 0.001)
	assert_eq(g.speed_of(9), 1.0)
	assert_eq(g.abilities_of(1), [])


func test_reads_tuning() -> void:
	var t := Growth.from_tuning(_tuning())
	assert_eq(t.grace_hours, 72.0)
	assert_eq(t.hours_per_segment, 24.0)
	assert_eq(t.passive_per_hour, 10.0)
	assert_eq(t.form_speed.size(), 3)


# ---------------------------------------------------------------- GameState

func test_earning_stops_at_evolve_point_and_is_ready() -> void:
	var gs := _state(950)
	watch_signals(gs)
	assert_eq(gs.gain_xp(100), 50)
	assert_eq(gs.xp, 1000)
	assert_true(gs.evolve_ready)
	assert_eq(gs.form(), 0, "still the old form")
	assert_eq(gs.segments(), 10, "at full length")
	assert_signal_emitted_with_parameters(gs, "evolve_ready_changed", [true])
	assert_eq(gs.gain_xp(100), 0, "XP pauses while ready")
	assert_eq(gs.xp, 1000)
	gs.free()


func test_evolve_starts_new_form_base_body() -> void:
	var gs := _state(2400)
	gs.gain_xp(500)
	assert_eq(gs.xp, 2500)
	assert_eq(gs.form(), 1)
	assert_eq(gs.segments(), 10)
	gs.evolve()
	assert_false(gs.evolve_ready)
	assert_eq(gs.form(), 2)
	assert_eq(gs.segments(), 0)
	assert_eq(gs.gain_xp(30), 30, "XP counts again")
	gs.free()


func test_evolve_ready_survives_restart() -> void:
	var gs := _state(900)
	gs.gain_xp(100)
	gs.save_now()
	gs.free()
	var gs2 := GameState.new()
	gs2.setup(_tuning(), PATH)
	assert_true(gs2.evolve_ready)
	assert_eq(gs2.form(), 0)
	assert_eq(gs2.segments(), 10)
	gs2.free()


func test_saved_ready_ignored_off_an_evolve_point() -> void:
	var gs := _state(950, 0.0, {"evolve_ready": true})
	assert_false(gs.evolve_ready)
	gs.free()


func test_care_xp_paused_and_cap_not_used_while_ready() -> void:
	var gs := _state(990)
	assert_true(gs.do_care("feed"))     # +10 XP lands exactly on 1000
	assert_true(gs.evolve_ready)
	assert_eq(gs.care.xp_today, 10)
	assert_true(gs.do_care("pet"))      # ready: no XP, cap untouched
	assert_eq(gs.xp, 1000)
	assert_eq(gs.care.xp_today, 10)
	gs.free()


func test_care_xp_cut_at_evolve_point_only_counts_what_was_added() -> void:
	var gs := _state(995)
	gs.do_care("play")                  # 15 XP, only 5 fit
	assert_eq(gs.xp, 1000)
	assert_eq(gs.care.xp_today, 5)
	gs.free()


func test_debug_plus_segment_goes_through_ready() -> void:
	var gs := _state(900)
	gs.plus_segment()
	assert_eq(gs.xp, 1000)
	assert_true(gs.evolve_ready)
	gs.plus_segment()                   # while ready: evolves
	assert_false(gs.evolve_ready)
	assert_eq(gs.form(), 1)
	gs.free()


func test_set_xp_clears_ready() -> void:
	var gs := _state(900)
	gs.gain_xp(100)
	gs.set_xp(1000)
	assert_false(gs.evolve_ready)
	assert_eq(gs.form(), 1)
	gs.free()


func test_passive_xp_while_open() -> void:
	var gs := _state(0)
	gs.set_meter("fun", 80.0)           # Happiness 80
	gs._passive(1.0)
	assert_eq(gs.xp, 10)
	gs._passive(0.06)                   # 0.6 XP: kept as a fraction
	assert_eq(gs.xp, 10)
	gs._passive(0.06)
	assert_eq(gs.xp, 11)
	gs.free()


func test_no_passive_xp_when_unhappy_or_ready() -> void:
	var gs := _state(995)
	for n in Meters.NAMES:
		gs.set_meter(n, 40.0)
	gs._passive(1.0)
	assert_eq(gs.xp, 995, "Happiness under 50")
	for n in Meters.NAMES:
		gs.set_meter(n, 80.0)
	gs._passive(1.0)
	assert_eq(gs.xp, 1000, "stops at the evolve point")
	gs._passive(5.0)
	assert_eq(gs.xp, 1000, "paused while ready")
	gs.free()


# ---------------------------------------------------------------- neglect on return

func test_weekend_away_is_free() -> void:
	var gs := _state(450, 70.0)
	assert_eq(gs.xp, 450)
	assert_eq(gs.pending_neglect, {})
	gs.free()


func test_week_away_loses_segments_and_keeps_progress() -> void:
	var gs := _state(450, 24.0 * 7)     # 4 segments lost
	assert_eq(gs.xp, 50)
	assert_eq(gs.pending_neglect["lost"], 4)
	assert_eq(gs.pending_neglect["from_segments"], 4)
	assert_eq(gs.pending_neglect["to_segments"], 0)
	gs.free()


func test_neglect_de_evolves_to_previous_form_with_9() -> void:
	var gs := _state(1150, 120.0)       # form 1 seg 1, 2 lost: -> form 1 seg 0 -> form 0 seg 9
	assert_eq(gs.form(), 0)
	assert_eq(gs.segments(), 9)
	assert_eq(gs.pending_neglect["from_form"], 1)
	assert_eq(gs.pending_neglect["to_form"], 0)
	gs.free()


func test_neglect_while_ready_clears_it() -> void:
	var gs := _state(2500, 96.0, {"evolve_ready": true})
	assert_false(gs.evolve_ready)
	assert_eq(gs.form(), 1)
	assert_eq(gs.segments(), 9)
	assert_eq(gs.pending_neglect["from_segments"], 10)
	gs.free()


func test_fully_grown_drops_and_counts_again() -> void:
	var gs := _state(5500, 96.0)
	assert_eq(gs.xp, 5300)
	assert_eq(gs.segments(), 14)
	for n in Meters.NAMES:
		gs.set_meter(n, 80.0)
	assert_eq(gs.gain_xp(20), 20)
	gs.free()


func test_form_0_base_cant_go_lower() -> void:
	var gs := _state(60, 24.0 * 10)
	assert_eq(gs.xp, 60)
	assert_eq(gs.pending_neglect, {}, "nothing lost, no sad event")
	gs.free()


func test_debug_make_evolve_ready() -> void:
	var gs := _state(1300)
	gs.make_evolve_ready()
	assert_eq(gs.xp, 2500)
	assert_true(gs.evolve_ready)
	assert_eq(gs.form(), 1)
	assert_eq(gs.segments(), 10)
	gs.set_xp(2600)
	gs.make_evolve_ready()           # last form: nothing to evolve into
	assert_false(gs.evolve_ready)
	assert_eq(gs.xp, 2600)
	gs.free()


# ---------------------------------------------------------------- done-when (plan Phase 6)

## Segment by segment through all 3 forms to fully grown, then all the way back down.
func test_up_through_all_forms_and_back_down() -> void:
	var gs := _state(0)
	var seen: Array[String] = []
	for i in 60:
		if gs.xp_math.is_fully_grown(gs.xp):
			break
		gs.plus_segment()
		seen.append("%d/%d%s" % [gs.form(), gs.segments(), "r" if gs.evolve_ready else ""])
	# form 0: 1..10 (10 = ready), evolve -> 1/0, form 1: 1..10 (ready), evolve -> 2/0, 1..15
	assert_eq(seen.size(), 10 + 1 + 10 + 1 + 15)
	assert_eq(seen[9], "0/10r")
	assert_eq(seen[10], "1/0")
	assert_eq(seen[20], "1/10r")
	assert_eq(seen[21], "2/0")
	assert_eq(seen[-1], "2/15")
	assert_eq(gs.xp, 5500)
	var down := 0
	while gs.lose_segments(1) == 1:
		down += 1
	# 15 in form 2, then form 1 from 9 (10 steps incl. de-evolve), then form 0 from 9 (10 steps)
	assert_eq(down, 15 + 10 + 10)
	assert_eq(gs.form(), 0)
	assert_eq(gs.segments(), 0)
	assert_eq(gs.xp, 0)
	gs.free()
