class_name GrowthFlow
extends Node
## What you see when the pet grows (design §5.5): a pop + sparkles at the tail and a
## "*Name* grew! 6/10" banner; at 15/15 in form 2, sparkles along the whole body and
## "*Name* is fully grown!". The segment that makes it evolve-ready gets no grow event
## (the evolve icon, step 4, is its event). Evolving and losing segments play their own
## events (later steps). Inside the log: the pop comes out of the hole, banner over the log.
## Neglect (step 6, design §5.4): after a long time away the pet shows up at its old
## length, then (a few seconds after start) a broken heart, the body shrinks a segment
## at a time with a sad puff at the tail, a de-evolve flickers white between the forms,
## and a "*Name* missed you… 6/10" banner. Waits while it's in the log, hidden, held
## or evolving. No click needed.
## Evolve-ready (step 4): an evolve icon bobs over the head (hidden while it's in the log)
## and the need bubbles go higher; a quick click on the pet starts the evolution.
## Sounds (Phase 7, main\sound.gd): pop when a segment grows, the jingle when fully
## grown, the sad note with the broken heart on return; the evolution screen plays its own.

const POP_TEX := preload("res://art/fx/pop.png")
const SPARKLE_TEX := preload("res://art/fx/sparkle.png")
const EVOLVE_TEX := preload("res://art/emotes/evolve.png")
const SMOKE_TEX := preload("res://art/fx/smoke.png")
const HEART_BROKEN_TEX := preload("res://art/emotes/heart_broken.png")

var state: GameState    # all set by main before add_child
var pet: Pet
var home: Home
var care_flow: CareFlow
var toolbar: CareToolbar
var tuning: ConfigFile
var sound: Sound  # set by main (null = no sounds)

var _banner_seconds := 2.5
var _full_seconds := 4.0
var _banner_dy := 58.0
var _form := 0
var _segs := 0
var _full := false
var _banner: BannerWindow
var _icon: FxWindow
var _icon_dy := 40.0
var _icon_bob := 3.0
var _icon_bob_speed := 3.0
var _need_lift := 36.0
var _t := 0.0
var _screen: EvolutionScreen
var _sad_delay := 3.0
var _sad_step := 0.35
var _sad_swaps := 10
var _sad_flick_start := 0.25
var _sad_flick_end := 0.06
var _sad_banner := 3.5
var _sad_busy := false


func _ready() -> void:
	_banner_seconds = float(tuning.get_value("grow", "banner_seconds", _banner_seconds))
	_full_seconds = float(tuning.get_value("grow", "full_seconds", _full_seconds))
	_banner_dy = float(tuning.get_value("grow", "banner_dy", _banner_dy))
	_icon_dy = float(tuning.get_value("grow", "icon_dy", _icon_dy))
	_icon_bob = float(tuning.get_value("grow", "icon_bob", _icon_bob))
	_icon_bob_speed = float(tuning.get_value("grow", "icon_bob_speed", _icon_bob_speed))
	_need_lift = float(tuning.get_value("grow", "need_lift", _need_lift))
	_sad_delay = float(tuning.get_value("neglect", "event_delay", _sad_delay))
	_sad_step = float(tuning.get_value("neglect", "shrink_step", _sad_step))
	_sad_swaps = int(tuning.get_value("neglect", "flicker_swaps", _sad_swaps))
	_sad_flick_start = float(tuning.get_value("neglect", "flicker_start", _sad_flick_start))
	_sad_flick_end = float(tuning.get_value("neglect", "flicker_end", _sad_flick_end))
	_sad_banner = float(tuning.get_value("neglect", "banner_seconds", _sad_banner))
	_remember()
	# Connected after main's set_body, so the body is already longer when this runs.
	state.xp_changed.connect(_on_xp_changed)
	# Ready / evolved / lost-ready: no grow event; just note the new body.
	state.evolve_ready_changed.connect(_on_evolve_ready_changed)
	_set_icon.call_deferred(state.evolve_ready)  # ready from the save: icon once the pet is up
	# Lost segments while away: main started the pet at its old length; play it a few s in.
	if not state.pending_neglect.is_empty():
		# Hold the care brain until it has played, or low meters after days away would
		# send it into the log to sulk first (it never starts in the log).
		care_flow.hold = true
		_sad(state.pending_neglect, _sad_delay)
	# A long gap while running (PC asleep): the body already shrank. If it can play now,
	# show the old length again (same frame, no jump) and play it shortly after; otherwise
	# (in the log, held) it keeps the real body until it can play.
	state.neglected.connect(func(info: Dictionary) -> void:
		if _sad_can_play() and not _sad_busy:
			pet.set_body(int(info["from_form"]), int(info["from_segments"]))
			care_flow.hold = true  # no sulk trip in the second before it plays
		_sad(info, 1.0))


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_icon):
		_icon.visible = pet.visible and not pet.in_home()


func _on_evolve_ready_changed(on: bool) -> void:
	_remember()
	_set_icon(on)


## Quick click on the pet while evolve-ready (design §5.5): anything out on the
## desktop is put away, then the evolution screen plays; the change is saved at
## its reveal (quitting before that leaves it ready).
func start_evolution() -> void:
	if state.evolve_ready:
		_play(true)


## Debug "Play evolution": plays the screen without changing anything (the current
## form at full length -> the next form; the last form plays itself).
func play_evolution() -> void:
	_play(false)


func is_evolving() -> bool:
	return is_instance_valid(_screen)


func _play(for_real: bool) -> void:
	if is_evolving():
		return
	care_flow.put_away_items("put away for evolving")
	care_flow.hold = true
	pet.set_busy(true, "evolve")
	var f := state.form()
	var last := state.xp_math.last_form()
	_screen = EvolutionScreen.new()
	_screen.tuning = tuning
	_screen.sound = sound
	_screen.pet_name = state.pet_name
	_screen.old_form = f
	_screen.old_segments = state.xp_math.segments_per_form[f] if not for_real else state.segments()
	_screen.new_form = mini(f + 1, last)
	if for_real:
		_screen.revealed.connect(state.evolve)
	_screen.finished.connect(_on_evolution_finished)
	# The pet, log and toolbar hide behind the screen (made last, so it's on top).
	pet.visible = false
	home.visible = false
	toolbar.visible = false
	add_child(_screen)


## Back on the desktop: the pet in its new base body, head where it was.
func _on_evolution_finished() -> void:
	_screen = null
	home.visible = true
	toolbar.visible = true
	pet.visible = true  # shown last so it stacks on top of the log and toolbar
	pet.set_busy(false, "evolve")
	care_flow.hold = false


func _set_icon(on: bool) -> void:
	care_flow.need_lift = _need_lift if on else 0.0
	if on and not is_instance_valid(_icon):
		_icon = FxWindow.new()
		_icon.texture = EVOLVE_TEX
		_icon.scale_px = care_flow.item_scale
		_icon.life = INF          # stays until it evolves (or loses the ready segment)
		_icon.rise = 0.0
		_icon.follow = _icon_point
		_icon.visible = pet.visible and not pet.in_home()
		add_child(_icon)
	elif not on and is_instance_valid(_icon):
		_icon.queue_free()
		_icon = null


# ---------------------------------------------------------------- neglect (sad event)

func _sad(info: Dictionary, delay: float) -> void:
	if _sad_busy:
		return  # one at a time; the running one ends on the real body anyway
	_sad_busy = true
	await get_tree().create_timer(delay).timeout
	while not _sad_can_play():
		await get_tree().create_timer(0.5).timeout
	pet.set_busy(true, "sad")
	care_flow.hold = true  # no sulk trip, bedtime or need bubbles in the middle of it
	var f := int(info["from_form"])
	var s := int(info["from_segments"])
	var to_f := int(info["to_form"])
	var to_s := int(info["to_segments"])
	pet.set_body(f, s)
	care_flow.fx(HEART_BROKEN_TEX, pet.over_head(36), 6.0, 2.0, 0.0,
		func() -> Vector2: return pet.over_head(36), 0.8)
	_sfx("sad")
	await get_tree().create_timer(0.6).timeout
	var guard := 0
	while (f != to_f or s != to_s) and guard < 100:
		guard += 1
		if s > 0:
			s -= 1
			pet.set_body(f, s)
			care_flow.fx(SMOKE_TEX, pet.tail_position(), 10.0, 0.7, 0.0, Callable(), 0.5)
			await get_tree().create_timer(_sad_step).timeout
		elif f > 0:
			var nf := f - 1
			var ns := state.xp_math.segments_per_form[nf] - 1
			await _sad_flicker(f, s, nf, ns)
			f = nf
			s = ns
		else:
			break
	pet.set_body(state.form(), state.segments())  # the real body, whatever happened meanwhile
	pet.rig.set_white(0.0)
	_show_banner("%s missed you…" % state.pet_name,
		"%d/%d" % [state.segments(), state.xp_math.segments_per_form[state.form()]], _sad_banner)
	pet.set_busy(false, "sad")
	care_flow.hold = false
	print("Neglect event played: lost %d segment(s)" % int(info["lost"]))
	state.pending_neglect = {}
	_sad_busy = false


func _sad_can_play() -> bool:
	return pet.visible and not pet.in_home() and not is_evolving() \
		and pet.state != Pet.State.DRAG


## De-evolve on the desktop: a white silhouette flickering new <-> old, faster, ending
## on the previous form; then its colours come back.
func _sad_flicker(f: int, s: int, nf: int, ns: int) -> void:
	pet.rig.set_white(1.0)
	care_flow.fx(SMOKE_TEX, pet.head_position(), 10.0, 0.8, 0.0, Callable(), 0.5)
	for i in _sad_swaps:
		var to_new := i % 2 == 0
		pet.set_body(nf if to_new else f, ns if to_new else s)
		pet.rig.set_white(1.0)  # a rebuilt body starts in colour
		var p := float(i) / maxf(1.0, _sad_swaps - 1.0)
		await get_tree().create_timer(lerpf(_sad_flick_start, _sad_flick_end, p)).timeout
	pet.set_body(nf, ns)
	pet.rig.set_white(1.0)
	await get_tree().create_timer(0.3).timeout
	pet.rig.set_white(0.0)
	await get_tree().create_timer(_sad_step).timeout


## Icon centre: over the head, bobbing gently.
func _icon_point() -> Vector2:
	return pet.over_head(_icon_dy) + Vector2(0, sin(_t * _icon_bob_speed) * _icon_bob)


func _remember() -> void:
	_form = state.form()
	_segs = state.segments()
	_full = state.xp_math.is_fully_grown(state.xp)


func _on_xp_changed(_xp: int) -> void:
	var f := state.form()
	var s := state.segments()
	var full := state.xp_math.is_fully_grown(state.xp)
	if f == _form and s > _segs and pet.visible:
		if full and not _full:
			_fully_grown()
		else:
			_grew(s, state.xp_math.segments_per_form[f])
	_form = f
	_segs = s
	_full = full


func _grew(segs: int, of: int) -> void:
	var at := home.door_position() if pet.in_home() else pet.tail_position()
	care_flow.fx(POP_TEX, at, 6.0, 0.5, 0.0, Callable(), 0.4)
	_sfx("pop")
	for i in 3:
		care_flow.fx(SPARKLE_TEX, at + Vector2(randf_range(-14, 14), randf_range(-10, 4)),
			24.0, 0.9, randf_range(-12, 12))
	_show_banner("%s grew!" % state.pet_name, "%d/%d" % [segs, of], _banner_seconds)


func _fully_grown() -> void:
	if pet.in_home():
		for i in 4:
			care_flow.fx(SPARKLE_TEX, home.door_position() + Vector2(randf_range(-16, 16), -4),
				30.0, 1.2, randf_range(-14, 14))
	else:
		for i in 8:
			var p := pet.body_point(i / 7.0)
			care_flow.fx(SPARKLE_TEX, p + Vector2(randf_range(-6, 6), randf_range(-16, 8)),
				28.0, 1.4, randf_range(-10, 10))
	_show_banner("%s is fully grown!" % state.pet_name, "", _full_seconds)
	_sfx("jingle")


## Starts a sound effect (main\sound.gd decides if it's heard); never waits.
func _sfx(sound_name: String) -> void:
	if sound != null:
		sound.play(sound_name)


## A banner over the pet from outside (the first-start hello, Phase 7 step 6).
func show_banner(text: String, extra: String, seconds: float) -> void:
	_show_banner(text, extra, seconds)


## True when a banner over the pet can be seen and nothing else is playing: the pet
## is shown and out of the log, no evolution, no sad event waiting or playing.
func can_greet() -> bool:
	return pet.visible and not pet.in_home() and not is_evolving() and not _sad_busy \
		and state.pending_neglect.is_empty() and pet.state != Pet.State.DRAG


func _show_banner(text: String, extra: String, seconds: float) -> void:
	if is_instance_valid(_banner):
		_banner.queue_free()
	_banner = BannerWindow.new()
	_banner.text = text
	_banner.extra = extra
	_banner.life = seconds
	_banner.area = pet.roam_area()
	_banner.follow = _banner_point
	add_child(_banner)


## Bottom-centre of the banner: over the head (above the need bubbles), or over the
## hole while it's in the log.
func _banner_point() -> Vector2:
	if pet.in_home():
		return home.door_position() + Vector2(0, -28)
	return pet.over_head(_banner_dy)
