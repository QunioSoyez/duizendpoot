class_name GrowthFlow
extends Node
## What you see when the pet grows (design §5.5): a pop + sparkles at the tail and a
## "*Name* grew! 6/10" banner; at 15/15 in form 2, sparkles along the whole body and
## "*Name* is fully grown!". The segment that makes it evolve-ready gets no grow event
## (the evolve icon, step 4, is its event). Evolving and losing segments play their own
## events (later steps). Inside the log: the pop comes out of the hole, banner over the log.
## Evolve-ready (step 4): an evolve icon bobs over the head (hidden while it's in the log)
## and the need bubbles go higher; a quick click on the pet starts the evolution.

const POP_TEX := preload("res://art/fx/pop.png")
const SPARKLE_TEX := preload("res://art/fx/sparkle.png")
const EVOLVE_TEX := preload("res://art/emotes/evolve.png")

var state: GameState    # all set by main before add_child
var pet: Pet
var home: Home
var care_flow: CareFlow
var toolbar: CareToolbar
var tuning: ConfigFile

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


func _ready() -> void:
	_banner_seconds = float(tuning.get_value("grow", "banner_seconds", _banner_seconds))
	_full_seconds = float(tuning.get_value("grow", "full_seconds", _full_seconds))
	_banner_dy = float(tuning.get_value("grow", "banner_dy", _banner_dy))
	_icon_dy = float(tuning.get_value("grow", "icon_dy", _icon_dy))
	_icon_bob = float(tuning.get_value("grow", "icon_bob", _icon_bob))
	_icon_bob_speed = float(tuning.get_value("grow", "icon_bob_speed", _icon_bob_speed))
	_need_lift = float(tuning.get_value("grow", "need_lift", _need_lift))
	_remember()
	# Connected after main's set_body, so the body is already longer when this runs.
	state.xp_changed.connect(_on_xp_changed)
	# Ready / evolved / lost-ready: no grow event; just note the new body.
	state.evolve_ready_changed.connect(_on_evolve_ready_changed)
	_set_icon.call_deferred(state.evolve_ready)  # ready from the save: icon once the pet is up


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


## Icon centre: over the head, bobbing gently.
func _icon_point() -> Vector2:
	return pet.head_position() + Vector2(0, -_icon_dy + sin(_t * _icon_bob_speed) * _icon_bob)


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
	return pet.head_position() + Vector2(0, -_banner_dy)
