class_name BannerWindow
extends Window
## A small text banner that floats over the pet for a few seconds, e.g.
## "Duizendpoot grew! 6/10" (design §5.5). Drawn in code like the meters panel
## (rounded dark box, light text). Its own fully click-through window that can
## follow a moving point, like the need bubbles.

var text := ""             # bright part (set before add_child)
var extra := ""            # dimmer part after it on the same line, e.g. "6/10"
var life := 2.5            # seconds on screen
var rise := 8.0            # screen px it floats up over its life
var start := Vector2.ZERO  # bottom-centre point on screen
var follow := Callable()   # optional: returns the bottom-centre point each frame
var area := Rect2i()       # kept inside this (empty = no clamping)

const FADE_IN := 0.15
const FADE_OUT := 0.4

var _panel: PanelContainer
var _age := 0.0


func _init() -> void:
	title = "Duizendpoot banner"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true
	mouse_passthrough = true
	visibility_changed.connect(func() -> void: FxWindow.let_clicks_through(self))
	size = Vector2i(1, 1)


func _ready() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1b2230f0")
	sb.border_color = Color("#3d4b60")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 5
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_panel.add_child(row)
	row.add_child(_label(text, Color.WHITE))
	if extra != "":
		row.add_child(_label(extra, Color("#9aa7b8")))
	_panel.modulate.a = 0.0
	_fit_size.call_deferred()


func _label(t: String, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", color)
	return l


func _fit_size() -> void:
	size = Vector2i(_panel.get_combined_minimum_size().ceil())
	_move()


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	var a := 1.0
	if _age < FADE_IN:
		a = _age / FADE_IN
	elif _age > life - FADE_OUT:
		a = (life - _age) / FADE_OUT
	_panel.modulate.a = clampf(a, 0.0, 1.0)
	_move()


func _move() -> void:
	if follow.is_valid():
		start = follow.call()
	var c := start + Vector2(0, -rise * (_age / life))
	var p := Vector2i((c - Vector2(size.x / 2.0, size.y)).round())
	if area.size != Vector2i.ZERO:
		p.x = clampi(p.x, area.position.x, maxi(area.position.x, area.end.x - size.x))
		p.y = clampi(p.y, area.position.y, maxi(area.position.y, area.end.y - size.y))
	position = p
