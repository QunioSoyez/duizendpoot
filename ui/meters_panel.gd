class_name MetersPanel
extends Window
## Small meters panel that floats next to the pet (design §5.1, plan Phase 3).
## Text + bars for now; meter icons come later from the art track.
## Own small window, like everything else on screen (design §4). Opened by a
## quick click on the pet or the tray's "Meters" item; × or another click closes it.

signal close_pressed

const GAP := 6  # screen px between the pet window and the panel
const ROWS := [
	["fullness", "Fullness", "#f0a040"],
	["energy", "Energy", "#f2d64b"],
	["cleanliness", "Clean", "#5ab4f0"],
	["fun", "Fun", "#f07ac8"],
	["affection", "Affection", "#f05a5a"],
]
const HAPPY_COLOR := "#7ad35a"
const XP_COLOR := "#a07af0"

var state: GameState  # set by main before add_child

var _title: Label
var _form_label: Label
var _bars := {}    # meter name -> ProgressBar
var _values := {}  # meter name -> Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _panel: PanelContainer


func _init() -> void:
	title = "Duizendpoot meters"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	_build()
	refresh()
	state.meters_changed.connect(refresh)
	_fit_size.call_deferred()


func _fit_size() -> void:
	size = Vector2i(_panel.get_combined_minimum_size().ceil())


## Keeps the panel just above the pet (below if there's no room), on screen.
func follow(pet_rect: Rect2i, area: Rect2i) -> void:
	var x := pet_rect.position.x + (pet_rect.size.x - size.x) / 2
	var y := pet_rect.position.y - size.y - GAP
	if y < area.position.y:
		y = pet_rect.end.y + GAP
	x = clampi(x, area.position.x, maxi(area.position.x, area.end.x - size.x))
	y = clampi(y, area.position.y, maxi(area.position.y, area.end.y - size.y))
	position = Vector2i(x, y)


func refresh() -> void:
	if state == null or _panel == null:
		return
	_title.text = state.pet_name
	var xm := state.xp_math
	var f := state.form()
	if xm.is_fully_grown(state.xp):
		_form_label.text = "Form %d · fully grown" % f
	else:
		_form_label.text = "Form %d · segment %d/%d" % [f, state.segments(),
			xm.segments_per_form[f]]
	if state.evolve_ready:
		_form_label.text += " · ready to evolve!"
	for row in ROWS:
		var n: String = row[0]
		var v := state.meters.get_meter(n)
		_bars[n].value = v
		_values[n].text = "%d" % roundi(v)
	var h := state.meters.happiness()
	_bars["happiness"].value = h
	_values["happiness"].text = "%d" % roundi(h)
	var p := xm.progress(state.xp)
	_xp_bar.max_value = p.y
	_xp_bar.value = p.x
	_xp_label.text = "XP %d · next segment %d/%d" % [state.xp, p.x, p.y]
	if state.evolve_ready:
		# XP waits at the evolve point (design §5.5): full bar, click the pet to evolve.
		_xp_bar.max_value = 1
		_xp_bar.value = 1
		_xp_label.text = "XP %d · click me to evolve" % state.xp
	elif xm.is_fully_grown(state.xp):
		_xp_label.text = "XP %d · fully grown" % state.xp


# ---------------------------------------------------------------- building

func _build() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1b2230f0")
	sb.border_color = Color("#3d4b60")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	_title = _label("", 13, Color.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 13)
	close.add_theme_color_override("font_color", Color("#9aa7b8"))
	close.pressed.connect(func() -> void: close_pressed.emit())
	top.add_child(close)
	_form_label = _label("", 11, Color("#c8d2e0"))
	box.add_child(_form_label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	for row in ROWS:
		_add_row(grid, row[0], row[1], Color(row[2]))
	_add_row(grid, "happiness", "Happiness", Color(HAPPY_COLOR))

	_xp_bar = _bar(Color(XP_COLOR))
	_xp_bar.custom_minimum_size = Vector2(0, 6)
	box.add_child(_xp_bar)
	_xp_label = _label("", 11, Color("#c8d2e0"))
	box.add_child(_xp_label)


func _add_row(grid: GridContainer, key: String, text: String, color: Color) -> void:
	var bold := key == "happiness"
	grid.add_child(_label(text, 12 if bold else 11, Color.WHITE if bold else Color("#c8d2e0")))
	var bar := _bar(color)
	bar.custom_minimum_size = Vector2(110, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(bar)
	_bars[key] = bar
	var val := _label("", 11, Color.WHITE)
	val.custom_minimum_size = Vector2(24, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(val)
	_values[key] = val


func _bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0e131b")
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
