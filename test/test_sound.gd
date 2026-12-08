extends GutTest
## Sound (main\sound.gd): silent while off or hidden, repeats spaced out, missing names ignored.

var sound: Sound
var heard: Array[String] = []


func before_each() -> void:
	heard.clear()
	sound = Sound.new()
	add_child_autofree(sound)
	sound.played.connect(func(n: String) -> void: heard.append(n))


func test_off_by_default_is_silent() -> void:
	sound.play("chirp")
	assert_eq(heard, [] as Array[String])


func test_plays_when_on() -> void:
	sound.on = true
	sound.play("chirp")
	sound.play("pop")
	assert_eq(heard, ["chirp", "pop"] as Array[String])


func test_hidden_is_silent_but_play_now_still_plays() -> void:
	sound.on = true
	sound.hidden = true
	sound.play("chirp")
	assert_eq(heard, [] as Array[String])
	sound.play_now("chirp")
	assert_eq(heard, ["chirp"] as Array[String])
	assert_true(sound.hidden, "play_now leaves hidden as it was")


func test_fast_repeats_are_spaced_out() -> void:
	sound.on = true
	sound.play("bubble")
	sound.play("bubble")  # within MIN_GAP
	sound.play("jingle")
	sound.play("jingle")  # no gap rule for the jingle
	assert_eq(heard, ["bubble", "jingle", "jingle"] as Array[String])


func test_unknown_name_is_ignored() -> void:
	sound.on = true
	sound.play("kazoo")
	assert_eq(heard, [] as Array[String])


func test_every_sound_file_is_there() -> void:
	for n in Sound.NAMES:
		assert_true(ResourceLoader.exists("res://audio/%s.wav" % n), n)


func test_boost_adds_to_volume() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "volume_db", -6.0)
	cfg.set_value("sound", "boost_db", {"munch": 8.0})
	var s := Sound.new()
	s.tuning = cfg
	add_child_autofree(s)
	s.on = true
	s.play("munch")
	s.play("chirp")
	var vols := []
	for c in s.get_children():
		if c is AudioStreamPlayer and c.stream != null:
			vols.append(c.volume_db)
	assert_eq(vols, [2.0, -6.0])
