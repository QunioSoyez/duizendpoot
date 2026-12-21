class_name FxWindow
extends Window
## A small effect (hearts, bubbles, Zzz's, sparkles): its own tiny window that
## floats up, fades and disappears (design §4: effects get their own window).
## Fully click-through. Can follow a moving point (emote bubbles over the head). Sheets are one row of square frames (SPEC §6).

var texture: Texture2D  # all set before add_child
var scale_px := 2
var start := Vector2.ZERO  # centre on screen
var rise := 24.0           # screen px it floats up over its life
var drift := 0.0           # screen px sideways over its life
var life := 1.0            # seconds
var fps := 6.0
var follow := Callable()   # optional: returns a screen point; start follows it (emote over the head)
var fade_from := 0.6       # share of its life before it starts fading

var _sprite: Sprite2D
var _age := 0.0


func _init() -> void:
	title = "Duizendpoot fx"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true
	mouse_passthrough = true  # (only passes clicks to our own windows; see let_clicks_through)
	visibility_changed.connect(func() -> void: let_clicks_through(self))


## Lets clicks through a whole window to the desktop and other apps (DuizWin; a
## passthrough polygon would clip drawing). Godot makes a new Windows window each time
## one is shown, so this runs every time it becomes visible. Also used by BannerWindow.
static func let_clicks_through(w: Window) -> bool:
	if not w.visible or not ClassDB.class_exists("DuizWin"):
		return false
	var win: RefCounted = ClassDB.instantiate("DuizWin")
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, w.get_window_id())
	if win.has_method("set_click_through") and win.set_click_through(hwnd):
		return true
	push_warning("%s: clicks can't pass through it (DuizWin DLL out of date?)." % w.title)
	return false


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.hframes = maxi(1, texture.get_width() / texture.get_height())  # square frames in one row
	_sprite.centered = false
	_sprite.scale = Vector2(scale_px, scale_px)
	add_child(_sprite)
	size = Vector2i(texture.get_width() / _sprite.hframes, texture.get_height()) * scale_px
	_move()


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	_sprite.frame = int(_age * fps) % _sprite.hframes
	var f := _age / life
	_sprite.modulate.a = 1.0 if f < fade_from else 1.0 - (f - fade_from) / (1.0 - fade_from)
	_move()


func _move() -> void:
	if follow.is_valid():
		start = follow.call()
	var f := _age / life
	var c := start + Vector2(drift * f, -rise * f)
	position = Vector2i((c - Vector2(size) / 2.0).round())
