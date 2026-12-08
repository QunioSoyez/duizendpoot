extends GutTest
## XP -> form + segments (design §5.4): 100/150/200 XP per segment, 10/10/15 segments.

var x: XpMath


func before_each() -> void:
	x = XpMath.new([100, 150, 200], [10, 10, 15])


func test_form_starts_and_max() -> void:
	assert_eq(x.starts, [0, 1000, 2500])
	assert_eq(x.max_xp, 5500)


func test_form_and_segments_table() -> void:
	# [xp, form, segments]
	var cases := [[0, 0, 0], [99, 0, 0], [100, 0, 1], [999, 0, 9], [1000, 1, 0],
		[1149, 1, 0], [1150, 1, 1], [2499, 1, 9], [2500, 2, 0], [5499, 2, 14],
		[5500, 2, 15], [9999, 2, 15], [-50, 0, 0]]
	for c in cases:
		assert_eq(x.form_of(c[0]), c[1], "form at %d" % c[0])
		assert_eq(x.segments_of(c[0]), c[2], "segments at %d" % c[0])


func test_tenth_segment_evolves() -> void:
	assert_eq(x.plus_segment(900), 1000)
	assert_eq(x.form_of(x.plus_segment(900)), 1)
	assert_eq(x.plus_segment(2350), 2500)


func test_plus_segment_from_part_way() -> void:
	assert_eq(x.plus_segment(150), 200)
	assert_eq(x.plus_segment(1100), 1150)


func test_fully_grown_stops() -> void:
	assert_eq(x.plus_segment(5300), 5500)
	assert_eq(x.plus_segment(5500), 5500)
	assert_true(x.is_fully_grown(5500))
	assert_false(x.is_fully_grown(5499))


func test_minus_segment() -> void:
	assert_eq(x.minus_segment(500), 400)
	assert_eq(x.minus_segment(450), 400)    # part-way: back to its segment's start
	assert_eq(x.minus_segment(100), 0)
	assert_eq(x.minus_segment(0), 0)
	assert_eq(x.minus_segment(5500), 5300)


func test_de_evolve_to_previous_form_with_9_segments() -> void:
	assert_eq(x.minus_segment(1000), 900)   # form 1, 0 segments -> form 0, 9
	assert_eq(x.segments_of(900), 9)
	assert_eq(x.minus_segment(2500), 2350)  # form 2, 0 segments -> form 1, 9
	assert_eq(x.form_of(2350), 1)
	assert_eq(x.segments_of(2350), 9)


func test_progress_toward_next_segment() -> void:
	assert_eq(x.progress(0), Vector2i(0, 100))
	assert_eq(x.progress(1075), Vector2i(75, 150))
	assert_eq(x.progress(5500), Vector2i(200, 200))


func test_reads_tuning_file() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://tuning.cfg"), OK)
	var t := XpMath.from_tuning(cfg)
	assert_eq(t.max_xp, 5500)
	assert_eq(t.segments_per_form, [10, 10, 15])


func test_next_evolve_point() -> void:
	assert_eq(x.next_evolve_point(0), 1000)
	assert_eq(x.next_evolve_point(999), 1000)
	assert_eq(x.next_evolve_point(1000), 2500)
	assert_eq(x.next_evolve_point(2500), -1)
	assert_true(x.is_evolve_point(1000))
	assert_true(x.is_evolve_point(2500))
	assert_false(x.is_evolve_point(0))
	assert_false(x.is_evolve_point(5500))


func test_gain_stops_at_evolve_point() -> void:
	assert_eq(x.gain(950, 30), 980)
	assert_eq(x.gain(950, 200), 1000)
	assert_eq(x.gain(1000, 200), 1200)
	assert_eq(x.gain(2450, 400), 2500)
	assert_eq(x.gain(5450, 400), 5500)
	assert_eq(x.gain(500, -50), 500)


func test_lose_segment() -> void:
	assert_eq(x.lose_segment(450), 350)     # keeps progress toward the next one
	assert_eq(x.lose_segment(1000), 900)    # no grown segments: form 0 with 9
	assert_eq(x.lose_segment(1050), 900)
	assert_eq(x.lose_segment(2500), 2350)   # form 1 with 9
	assert_eq(x.lose_segment(5500), 5300)   # fully grown: 14/15
	assert_eq(x.lose_segment(60), 60)       # form 0 base can't go lower
	assert_eq(x.lose_segment(0), 0)
