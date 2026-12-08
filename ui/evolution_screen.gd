class_name EvolutionScreen
extends Window
## The full-screen evolution sequence (design §5.5), Pokémon-style:
##   backdrop fades in, the old form appears at 4x -> "What? *Name* is evolving!" ->
##   smoke billows in while the pet, now a white silhouette, flickers between the old
##   and new forms, faster and faster -> white flash, smoke blows away -> the new form
##   in full colour with sparkles and "*Name* evolved!" / "Form N" -> "click to continue".
## One borderless window over the whole primary monitor, made only for the sequence
## and freed after (created last, so it stacks on top of everything; no always_on_top
## toggling). Emits `revealed` at the reveal (the caller saves the change there) and
## `finished` once it has faded out. Timings in tuning.cfg [evolve].
## Sounds (Phase 7, main\sound.gd): whoosh at the flash, jingle at the reveal.

signal revealed
signal finished

const SMOKE_TEX := preload("res://art/fx/smoke.png")
const SPARKLE_TEX := preload("res://art/fx/sparkle.png")

enum Phase { INTRO, SMOKE, FLASH, REVEAL, WAIT, FADE_OUT }

var tuning: ConfigFile  # all set before add_child
var sound: Sound        # null = no sounds
var pet_name := "Duizendpoot"
var old_form := 0
var old_segments := 10
var new_form := 1

var _fade_in := 0.5
var _text_at := 0.5
var _smoke_at := 1.5
var _flash_at := 5.5
var _reveal_at := 6.0
var _continue_after := 1.0
var _fade_out := 0.5
var _backdrop_alpha := 0.6
var _scale := 4
var _flicker_start := 0.5
var _flicker_end := 0.05
var _white_ramp := 0.3
var _smoke_every := 0.12
var _smoke_scale := 3

var _root: Node2D
var _backdrop: ColorRect
var _back: Node2D   # smoke behind the pet
var _front: Node2D  # smoke and sparkles in front of the pet (text and flash stay on top)
var _flash: ColorRect
var _old: PetRig
var _new: PetRig
var _title: Label
var _sub: Label
var _hint: Label
var _center := Vector2.ZERO
var _body_half := Vector2.ZERO  # half size of the bigger body on screen
var _t := 0.0
var _phase := Phase.INTRO
var _flick_t := 0.0
var _showing_new := false
var _smoke_t := 0.0
var _puffs: Array[Dictionary] = []    # {sprite, vel, age, life}
var _sparkles: Array[Dictionary] = []
var _out_t := 0.0


func _init() -> void:
	title = "Duizendpoot evolution"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true


func _ready() -> void:
	_read_tuning()
	var scr := DisplayServer.get_primary_screen()
	position = DisplayServer.screen_get_position(scr)
	size = DisplayServer.screen_get_size(scr)
	_center = Vector2(size) / 2.0

	_root = Node2D.new()
	add_child(_root)
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0, 0, 0, _backdrop_alpha)
	_backdrop.size = Vector2(size)
	_backdrop.modulate.a = 0.0
	_root.add_child(_backdrop)
	_back = Node2D.new()
	_root.add_child(_back)

	_old = _make_rig(old_form, old_segments)
	_new = _make_rig(new_form, 0)
	_front = Node2D.new()
	_root.add_child(_front)
	_new.visible = false
	_old.modulate.a = 0.0
	var top := _center.y - _body_half.y

	_title = _label(30, Color.WHITE)
	_title.text = "What? %s is evolving!" % pet_name
	_title.position = Vector2(0, top - 90)
	_title.visible = false
	_sub = _label(20, Color("#c8d2e0"))
	_sub.position = Vector2(0, top - 50)
	_sub.visible = false
	_hint = _label(20, Color("#e0e6ef"))
	_hint.text = "click to continue"
	_hint.position = Vector2(0, _center.y + _body_half.y + 40)
	_hint.visible = false

	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.size = Vector2(size)
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	window_input.connect(_on_input)
	grab_focus()
	print("Evolution: form %d -> %d" % [old_form, new_form])


func _read_tuning() -> void:
	if tuning == null:
		return
	var g := func(k: String, d: Variant) -> Variant: return tuning.get_value("evolve", k, d)
	_fade_in = float(g.call("fade_in", _fade_in))
	_text_at = float(g.call("text_at", _text_at))
	_smoke_at = float(g.call("smoke_at", _smoke_at))
	_flash_at = float(g.call("flash_at", _flash_at))
	_reveal_at = float(g.call("reveal_at", _reveal_at))
	_continue_after = float(g.call("continue_after", _continue_after))
	_fade_out = float(g.call("fade_out", _fade_out))
	_backdrop_alpha = float(g.call("backdrop_alpha", _backdrop_alpha))
	_scale = maxi(1, int(g.call("scale", _scale)))
	_flicker_start = float(g.call("flicker_start", _flicker_start))
	_flicker_end = float(g.call("flicker_end", _flicker_end))
	_white_ramp = float(g.call("white_ramp", _white_ramp))
	_smoke_every = float(g.call("smoke_every", _smoke_every))
	_smoke_scale = maxi(1, int(g.call("smoke_scale", _smoke_scale)))


## A second body built from the pet's own art (same rig as the desktop pet),
## facing left, legs resting, centred on the screen.
func _make_rig(form: int, grown: int) -> PetRig:
	var r := PetRig.new()
	_root.add_child(r)
	r.build(form, 0)  # loads form.json so base_segments is known
	r.build(form, r.base_segments + clampi(grown, 0, r.max_grown))
	r.set_legs(0.0, false, 1)
	r.scale = Vector2(_scale, _scale)
	var flat := r.flat_rect()
	r.position = (_center - (flat.position + flat.size / 2.0) * _scale).round()
	_body_half = _body_half.max(flat.size * _scale / 2.0)
	return r


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(size.x, font_size + 12)
	_root.add_child(l)
	return l


func _process(delta: float) -> void:
	_t += delta
	match _phase:
		Phase.INTRO:
			var a := clampf(_t / _fade_in, 0.0, 1.0)
			_backdrop.modulate.a = a
			_old.modulate.a = a
			_title.visible = _t >= _text_at
			if _t >= _smoke_at:
				_phase = Phase.SMOKE
		Phase.SMOKE:
			_smoke_step(delta)
			if _t >= _flash_at:
				_phase = Phase.FLASH
				_blow_smoke()
				if sound != null:
					sound.play("whoosh")
		Phase.FLASH:
			var f := (_t - _flash_at) / maxf(0.01, _reveal_at - _flash_at)
			_flash.modulate.a = 1.0 - absf(f * 2.0 - 1.0)  # up to full white, then back
			if _t >= _reveal_at:
				_reveal()
		Phase.REVEAL:
			if _t >= _reveal_at + _continue_after:
				_phase = Phase.WAIT
				_hint.visible = true
		Phase.WAIT:
			_hint.modulate.a = 0.6 + 0.4 * sin(_t * 3.0)
		Phase.FADE_OUT:
			_out_t += delta
			_root.modulate.a = 1.0 - clampf(_out_t / _fade_out, 0.0, 1.0)
			if _out_t >= _fade_out:
				finished.emit()
				queue_free()
				return
	_move_puffs(delta)
	_move_sparkles(delta)


## Smoke billows in; the pet turns white and flickers old <-> new, faster and faster.
func _smoke_step(delta: float) -> void:
	var p := clampf((_t - _smoke_at) / maxf(0.01, _flash_at - _smoke_at), 0.0, 1.0)
	var w := clampf((_t - _smoke_at) / maxf(0.01, _white_ramp), 0.0, 1.0)
	_old.set_white(w)
	_new.set_white(w)
	var interval := lerpf(_flicker_start, _flicker_end, p * p)
	_flick_t += delta
	if w >= 1.0 and _flick_t >= interval:
		_flick_t = 0.0
		_showing_new = not _showing_new
		_old.visible = not _showing_new
		_new.visible = _showing_new
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = _smoke_every
		_add_puff()


func _add_puff() -> void:
	var s := Sprite2D.new()
	s.texture = SMOKE_TEX
	s.hframes = maxi(1, SMOKE_TEX.get_width() / SMOKE_TEX.get_height())
	s.scale = Vector2(_smoke_scale, _smoke_scale)
	var spread := _body_half + Vector2(40, 30)
	s.position = _center + Vector2(randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y))
	s.modulate.a = 0.0
	(_back if randf() < 0.5 else _front).add_child(s)
	var to_center := (_center - s.position).normalized()
	_puffs.append({"sprite": s, "vel": to_center * randf_range(6, 18), "age": 0.0,
		"life": randf_range(1.2, 1.8)})


## The flash: every puff blows outward and fades fast.
func _blow_smoke() -> void:
	for p in _puffs:
		var s: Sprite2D = p["sprite"]
		p["vel"] = (s.position - _center).normalized() * randf_range(500, 900)
		p["life"] = p["age"] + 0.5


func _move_puffs(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var p := _puffs[i]
		var s: Sprite2D = p["sprite"]
		p["age"] += delta
		var f: float = p["age"] / p["life"]
		if f >= 1.0:
			s.queue_free()
			_puffs.remove_at(i)
			continue
		s.position += p["vel"] * delta
		s.frame = mini(s.hframes - 1, int(f * s.hframes * 1.5))
		s.modulate.a = minf(1.0, f * 5.0) * (1.0 - maxf(0.0, f - 0.6) / 0.4)


## The new form in full colour, sparkles, "*Name* evolved!" / "Form N".
func _reveal() -> void:
	_phase = Phase.REVEAL
	_flash.modulate.a = 0.0
	_old.visible = false
	_new.visible = true
	_new.set_white(0.0)
	_new.modulate.a = 1.0
	_title.text = "%s evolved!" % pet_name
	_sub.text = "Form %d" % new_form
	_sub.visible = true
	for i in 12:
		var s := Sprite2D.new()
		s.texture = SPARKLE_TEX
		s.hframes = maxi(1, SPARKLE_TEX.get_width() / SPARKLE_TEX.get_height())
		s.scale = Vector2(2, 2)
		var spread := _body_half + Vector2(30, 30)
		s.position = _center + Vector2(randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y))
		_front.add_child(s)
		_sparkles.append({"sprite": s, "age": -randf_range(0.0, 0.8), "life": 1.2})
	print("Evolution: revealed form %d" % new_form)
	if sound != null:
		sound.play("jingle")
	revealed.emit()


func _move_sparkles(delta: float) -> void:
	for i in range(_sparkles.size() - 1, -1, -1):
		var p := _sparkles[i]
		var s: Sprite2D = p["sprite"]
		p["age"] += delta
		var f: float = p["age"] / p["life"]
		if f >= 1.0:
			s.queue_free()
			_sparkles.remove_at(i)
			continue
		s.visible = f >= 0.0
		s.position.y -= 30.0 * delta
		s.frame = int(maxf(0.0, p["age"]) * 8.0) % s.hframes
		s.modulate.a = 1.0 if f < 0.6 else 1.0 - (f - 0.6) / 0.4


## A click anywhere, or Esc / Enter / Space, once "click to continue" shows.
func _on_input(event: InputEvent) -> void:
	if _phase != Phase.WAIT:
		return
	var go := false
	if event is InputEventMouseButton and event.pressed:
		go = true
	elif event is InputEventKey and event.pressed and not event.echo:
		go = event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if go:
		_phase = Phase.FADE_OUT
		_out_t = 0.0
