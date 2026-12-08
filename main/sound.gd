class_name Sound
extends Node
## Plays the short sound effects (design §9 Round 8 P8). Files are audio\<name>.wav,
## made by tools\sfx\make_sfx.py and replaceable (same name). A missing file is
## skipped with one warning; nothing here can stop or delay anything else: play()
## only starts a player and returns at once.
## Silent while the tray Sound item is off (settings.sound_on, off by default) or
## while the pet is hidden (tray, hotkey, another app full-screen); main sets both.
## Loudness: tuning [sound] volume_db (every effect) + boost_db (per sound, e.g. a quiet
## replacement file).

signal played(sound_name: String)  # a sound actually started (tests, debugging)

const NAMES := ["munch", "chirp", "bubble", "bounce", "pop", "sad", "whoosh", "jingle"]
const VOICES := 6  # sounds at once
## Shortest gap between two of the same sound (seconds), so fast repeats don't pile up.
const MIN_GAP := {"bubble": 0.15, "bounce": 0.06, "munch": 0.1, "chirp": 0.15}

var tuning: ConfigFile  # set by main before add_child
var on := false         # tray Sound (settings.sound_on)
var hidden := false     # pet hidden by the user or by a full-screen app

var _streams := {}      # name -> AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next := 0         # next player to use
var _last := {}         # name -> msec it last played
var _db := -6.0         # tuning [sound] volume_db
var _boost := {}        # name -> extra dB (tuning [sound] boost_db)


func _ready() -> void:
	if tuning != null:
		_db = float(tuning.get_value("sound", "volume_db", _db))
		var b = tuning.get_value("sound", "boost_db", {})
		if b is Dictionary:
			_boost = b
	for n in NAMES:
		var path := "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
		else:
			push_warning("Sound %s not found (run tools\\sfx\\make_sfx.py, then --import)." % path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## Starts a sound (if sound is on and the pet is shown). Returns right away.
func play(sound_name: String) -> void:
	if not on or hidden or not _streams.has(sound_name):
		return
	var now := Time.get_ticks_msec()
	if _last.has(sound_name) and now - int(_last[sound_name]) < int(float(MIN_GAP.get(sound_name, 0.0)) * 1000.0):
		return
	_last[sound_name] = now
	var p := _free_player()
	p.stream = _streams[sound_name]
	p.volume_db = _db + float(_boost.get(sound_name, 0.0))
	p.play()
	played.emit(sound_name)


## Plays even while hidden (the tray Sound item's "it works" chirp).
func play_now(sound_name: String) -> void:
	var was := hidden
	hidden = false
	play(sound_name)
	hidden = was


## Players are used in turn, so when all are busy the oldest sound is the one cut off.
func _free_player() -> AudioStreamPlayer:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	return p
