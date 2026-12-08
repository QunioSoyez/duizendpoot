class_name Home
extends Window
## The pet's log home (design §4, §5.3). A log in the bottom-right corner of the
## primary work area, with the care toolbar beside it. The pet crawls in and out
## through the hole in its left end (Phase 5); frame 2 shows eyes in the hole
## while the pet is inside. Own small window; the whole log is clickable.

signal clicked

const TEX := preload("res://art/home/log.png")
const FRAMES := 2               # 1 = empty, 2 = pet inside (eyes in the hole)
const DOOR := Vector2(7, 12)   # hole centre (art px) in Michael's new log art (Dec 8; hole x 4-9, y 6-18); was (10, 13) in his Dec 7 log

var scale_px := 2              # set by main before add_child (pet size); later set_scale_px()
var margin := Vector2i(8, 0)   # gap from the work area's bottom-right corner (screen px)

var blink_every := 5.0       # seconds between eye blinks while the pet is inside (give or take 1 s)
var blink_seconds := 0.15    # how long the eyes stay shut

var _sprite: Sprite2D
var _occupied := false
var _blink_left := 0.0


func _init() -> void:
	title = "Duizendpoot home"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = FRAMES
	_sprite.centered = false
	add_child(_sprite)
	_apply_size()
	window_input.connect(_on_window_input)


## Tray "Pet size" (Phase 7): the log is drawn at the pet's size. Same window,
## resized in place (re-creating windows would change the stacking order).
## Call place() again afterwards.
func set_scale_px(px: int) -> void:
	if px == scale_px:
		return
	scale_px = px
	if is_node_ready():
		_apply_size()


func _apply_size() -> void:
	_sprite.scale = Vector2(scale_px, scale_px)
	size = Vector2i(TEX.get_width() / FRAMES, TEX.get_height()) * scale_px
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0),
		Vector2(size), Vector2(0, size.y)])


## Puts the log near the bottom-right corner of the work area, leaving
## reserve_right screen px to its right for the care toolbar.
func place(area: Rect2i, reserve_right := 0) -> void:
	position = Vector2i(area.end.x - margin.x - reserve_right - size.x,
		area.end.y - size.y - margin.y)


func screen_rect() -> Rect2i:
	return Rect2i(position, size)


## Centre of the hole on screen: where the pet's head goes in and comes out.
func door_position() -> Vector2:
	return Vector2(position) + (DOOR + Vector2(0.5, 0.5)) * scale_px


## Shows eyes in the hole while the pet is inside.
func set_occupied(on: bool) -> void:
	_occupied = on
	_blink_left = _next_blink()
	_sprite.frame = 1 if on else 0


## While the pet is inside, the eyes blink (hole goes dark for a moment) so it
## doesn't look stuck.
func _process(delta: float) -> void:
	if not _occupied:
		return
	_blink_left -= delta
	if _blink_left <= 0.0:
		_sprite.frame = 0
		if _blink_left <= -blink_seconds:
			_sprite.frame = 1
			_blink_left = _next_blink()


func _next_blink() -> float:
	return maxf(0.5, blink_every + randf_range(-1.0, 1.0))


func _on_window_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		clicked.emit()
