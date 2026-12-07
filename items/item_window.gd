class_name ItemWindow
extends Window
## A care item out on the desktop (food now; sponge and ball later). Its own
## small always-on-top window, the size of the item; the whole item is
## clickable. While dragged it stays centred on the cursor, and letting go of
## the left button drops it.

signal dropped(center: Vector2)  # screen px
signal grabbed                   # picked up again after being dropped

var texture: Texture2D  # set before add_child
var scale_px := 2
var pickable := true
var dragging := false

var _sprite: Sprite2D


func _init() -> void:
	title = "Duizendpoot item"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.centered = false
	_sprite.scale = Vector2(scale_px, scale_px)
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(Vector2.ZERO, texture.get_size())
	add_child(_sprite)
	size = Vector2i(texture.get_size()) * scale_px
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0),
		Vector2(size), Vector2(0, size.y)])
	window_input.connect(_on_window_input)


func center() -> Vector2:
	return Vector2(position) + Vector2(size) / 2.0


func set_center(c: Vector2) -> void:
	position = Vector2i((c - Vector2(size) / 2.0).round())


func screen_rect() -> Rect2i:
	return Rect2i(position, size)


func begin_drag() -> void:
	dragging = true
	set_center(Vector2(DisplayServer.mouse_get_position()))


func drop() -> void:
	if not dragging:
		return
	dragging = false
	dropped.emit(center())


## Shows the item partly eaten: 0 = whole, 1 = gone. Bites come off the left
## in whole art pixels (no blurry scaling).
func set_eaten(frac: float) -> void:
	var w := texture.get_width()
	var keep := clampi(roundi(w * (1.0 - frac)), 0, w)
	_sprite.region_rect = Rect2(w - keep, 0, keep, texture.get_height())
	_sprite.position.x = (w - keep) * scale_px


func _process(_delta: float) -> void:
	if not dragging:
		return
	set_center(Vector2(DisplayServer.mouse_get_position()))
	# Let go anywhere (even over another app): the release may never reach this window.
	if DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT == 0:
		drop()


func _on_window_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and pickable and not dragging:
		begin_drag()
		grabbed.emit()
	elif not mb.pressed and dragging:
		drop()
