class_name Home
extends Window
## The pet's log home (design §4, §5.3). Phase 4: a static log in the bottom-right
## corner of the primary work area, with the care toolbar beside it. Going in
## and out, hiding and sulking come in Phase 5. Own small window; the whole log
## is clickable (a click will put the pet to sleep in a later step).

signal clicked

const TEX := preload("res://art/home/log.png")

var scale_px := 2              # set by main before add_child (tuning [pet] scale)
var margin := Vector2i(8, 0)   # gap from the work area's bottom-right corner (screen px)


func _init() -> void:
	title = "Duizendpoot home"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = TEX
	s.centered = false
	s.scale = Vector2(scale_px, scale_px)
	add_child(s)
	size = Vector2i(TEX.get_size()) * scale_px
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0),
		Vector2(size), Vector2(0, size.y)])
	window_input.connect(_on_window_input)


## Puts the log in the bottom-right corner of the work area.
func place(area: Rect2i) -> void:
	position = Vector2i(area.end.x - size.x - margin.x, area.end.y - size.y - margin.y)


func screen_rect() -> Rect2i:
	return Rect2i(position, size)


func _on_window_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		clicked.emit()
