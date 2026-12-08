class_name ItemWindow
extends Window
## A care item out on the desktop (food, sponge, ball). Its own small
## always-on-top window, the size of the item; the whole item is clickable.
## While dragged it stays centred on the cursor, and letting go of the left
## button drops it.
## Throwable items (the ball) keep the speed the mouse had when let go: they
## fly with little hops, bounce off the work area's edges and roll to a stop.
## The window is taller by the hop height so the hop never gets cut off;
## center() is always the item's spot on the "ground".

signal dropped(center: Vector2)  # screen px
signal grabbed                   # picked up again after being dropped
signal bounced                   # thrown: hit a screen edge or landed from a hop (sound)

const BOUNCE_SOUND_SPEED := 80.0  # px/s: softer hits than this make no bounce sound
const SAMPLE_SECONDS := 0.1  # throw speed = mouse movement over this last bit of the drag

var texture: Texture2D  # set before add_child
var scale_px := 2
var pickable := true
var dragging := false

# Throwing: all set before add_child (CareFlow reads them from tuning [play]).
var throwable := false
var area := Rect2()        # where a thrown item may roll (screen px)
var fling_min := 150.0     # slower let-go = just dropped
var max_speed := 2000.0
var friction := 600.0      # px/s lost per second while rolling
var air_drag := 0.8        # share of speed lost per second (always)
var wall_bounce := 0.6
var hop_px := 36.0
var hop_factor := 0.04     # hop height (px) per px/s of throw speed
var gravity := 1200.0
var vel := Vector2.ZERO    # screen px/s

var _sprite: Sprite2D
var _pos := Vector2.ZERO   # ground centre (float; the window snaps to whole px)
var _hop_room := 0
var _z := 0.0              # hop height (px)
var _vz := 0.0
var _samples: Array = []   # [seconds, Vector2] while dragging


func _init() -> void:
	title = "Duizendpoot item"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	_hop_room = ceili(hop_px) if throwable else 0
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.centered = false
	_sprite.scale = Vector2(scale_px, scale_px)
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(Vector2.ZERO, texture.get_size())
	_sprite.position.y = _hop_room
	add_child(_sprite)
	size = Vector2i(texture.get_size()) * scale_px + Vector2i(0, _hop_room)
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0),
		Vector2(size), Vector2(0, size.y)])
	window_input.connect(_on_window_input)


func center() -> Vector2:
	return _pos


func set_center(c: Vector2) -> void:
	_pos = c
	position = Vector2i((c - _ground_offset()).round())


func screen_rect() -> Rect2i:
	return Rect2i(position, size)


## True while a thrown item is still flying or rolling.
func is_moving() -> bool:
	return vel != Vector2.ZERO or _z > 0.0 or _vz != 0.0


## Stops a thrown item where it is (e.g. the pet caught it).
func stop() -> void:
	vel = Vector2.ZERO
	_z = 0.0
	_vz = 0.0
	if _sprite != null:
		_sprite.position.y = _hop_room


func begin_drag() -> void:
	dragging = true
	stop()
	_samples.clear()
	set_center(Vector2(DisplayServer.mouse_get_position()))


func drop() -> void:
	if not dragging:
		return
	dragging = false
	if throwable:
		if area.has_area():
			set_center(_pos.clamp(area.position + _half(), area.end - _half()))
		var v := _release_velocity()
		if v.length() >= fling_min:
			vel = v.limit_length(max_speed)
			var h := minf(hop_px, vel.length() * hop_factor)
			_vz = sqrt(2.0 * gravity * h)
	dropped.emit(center())


## Shows the item partly eaten: 0 = whole, 1 = gone. Bites come off the left
## in whole art pixels (no blurry scaling).
func set_eaten(frac: float) -> void:
	var w := texture.get_width()
	var keep := clampi(roundi(w * (1.0 - frac)), 0, w)
	_sprite.region_rect = Rect2(w - keep, 0, keep, texture.get_height())
	_sprite.position.x = (w - keep) * scale_px


func _process(delta: float) -> void:
	if dragging:
		var m := Vector2(DisplayServer.mouse_get_position())
		set_center(m)
		_sample(m)
		# Let go anywhere (even over another app): the release may never reach this window.
		if DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT == 0:
			drop()
	elif is_moving():
		_roll(delta)


# ---------------------------------------------------------------- throwing

func _ground_offset() -> Vector2:
	return Vector2(size.x / 2.0, _hop_room + (size.y - _hop_room) / 2.0)


func _half() -> Vector2:
	return Vector2(size.x, size.y - _hop_room) / 2.0


func _sample(m: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_samples.append([now, m])
	while _samples.size() > 2 and now - float(_samples[0][0]) > SAMPLE_SECONDS:
		_samples.pop_front()


func _release_velocity() -> Vector2:
	if _samples.size() < 2:
		return Vector2.ZERO
	var a: Array = _samples[0]
	var b: Array = _samples[_samples.size() - 1]
	var dt := float(b[0]) - float(a[0])
	if dt < 0.01:
		return Vector2.ZERO
	return (Vector2(b[1]) - Vector2(a[1])) / dt


func _roll(delta: float) -> void:
	var p := _pos + vel * delta
	if area.has_area():
		var lo := area.position + _half()
		var hi := area.end - _half()
		if p.x < lo.x or p.x > hi.x:
			p.x = clampf(p.x, lo.x, hi.x)
			if absf(vel.x) >= BOUNCE_SOUND_SPEED:
				bounced.emit()
			vel.x = -vel.x * wall_bounce
		if p.y < lo.y or p.y > hi.y:
			p.y = clampf(p.y, lo.y, hi.y)
			if absf(vel.y) >= BOUNCE_SOUND_SPEED:
				bounced.emit()
			vel.y = -vel.y * wall_bounce
	vel *= exp(-air_drag * delta)
	if _z <= 0.0 and _vz == 0.0:
		vel = vel.move_toward(Vector2.ZERO, friction * delta)  # rolling on the ground
	if _z > 0.0 or _vz > 0.0:
		_vz -= gravity * delta
		_z += _vz * delta
		if _z <= 0.0:
			_z = 0.0
			if -_vz >= BOUNCE_SOUND_SPEED:
				bounced.emit()
			_vz = -_vz * 0.5  # smaller hop each bounce
			if _vz < 60.0:
				_vz = 0.0
	if vel.length() < 5.0 and _z <= 0.0 and _vz == 0.0:
		vel = Vector2.ZERO
	_sprite.position.y = _hop_room - roundi(_z)
	set_center(p)


func _on_window_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and pickable and not dragging:
		begin_drag()
		grabbed.emit()
	elif not mb.pressed and dragging:
		drop()
