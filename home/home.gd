class_name Home
extends Window
## The pet's log home (design §4, §5.3). A log in the bottom-right corner of the
## primary work area, with the care toolbar beside it. The pet crawls in and out
## through the hole in its left end (Phase 5); frame 2 shows eyes in the hole
## while the pet is inside. Own small window; the whole log is clickable.

signal clicked

const TEX := preload("res://art/home/log.png")
const FRAMES := 2               # 1 = empty, 2 = pet inside (eyes in the hole)
const DOOR := Vector2(7, 12)    # hole centre (art px); same as LOG_HOLE in tools/art/make_placeholders.py

var scale_px := 2              # set by main before add_child (tuning [pet] scale)
var margin := Vector2i(8, 0)   # gap from the work area's bottom-right corner (screen px)

var _sprite: Sprite2D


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
	_sprite.scale = Vector2(scale_px, scale_px)
	add_child(_sprite)
	size = Vector2i(TEX.get_width() / FRAMES, TEX.get_height()) * scale_px
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0),
		Vector2(size), Vector2(0, size.y)])
	window_input.connect(_on_window_input)


## Puts the log in the bottom-right corner of the work area.
func place(area: Rect2i) -> void:
	position = Vector2i(area.end.x - size.x - margin.x, area.end.y - size.y - margin.y)


func screen_rect() -> Rect2i:
	return Rect2i(position, size)


## Centre of the hole on screen: where the pet's head goes in and comes out.
func door_position() -> Vector2:
	return Vector2(position) + (DOOR + Vector2(0.5, 0.5)) * scale_px


## Shows eyes in the hole while the pet is inside.
func set_occupied(on: bool) -> void:
	_sprite.frame = 1 if on else 0


func _on_window_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		clicked.emit()
