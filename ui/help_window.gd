class_name HelpWindow
extends Window
## Tray "Help" (design §7, §9 Round 8 P9): the owner guide in 5 short pages
## (HelpText), with tabs across the top. Same look as the meters panel; pictures
## beside their lines are the game's own art. Opens in the middle of the work area,
## stays open until × / Esc / tray Help again, and can be dragged by its title.
## Sized to the tallest page, so it doesn't jump when you change tabs.

const TEXT_W := 330  # px of text beside the icons
const ICON := 32     # icon column (art is 32x32; strips use their first frame)

var info := {}  # set by main before each open(): name, hotkey, grace_days, low

var _panel: PanelContainer
var _title: Label
var _tabs: HBoxContainer
var _pages: Control  # holds one VBox per page; only the current one is visible
var _page := 0
var _group := ButtonGroup.new()


func _init() -> void:
	title = "Duizendpoot help"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	visible = false


func _ready() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1b2230f0")
	sb.border_color = Color("#3d4b60")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	# Title row: drag it to move the window; × closes.
	var top := HBoxContainer.new()
	box.add_child(top)
	_title = _label("Help", 14, Color.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_title.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_title.gui_input.connect(_on_title_input)
	top.add_child(_title)
	var close_b := Button.new()
	close_b.text = "×"
	close_b.flat = true
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 14)
	close_b.add_theme_color_override("font_color", Color("#9aa7b8"))
	close_b.pressed.connect(close)
	top.add_child(close_b)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	box.add_child(_tabs)
	for i in HelpText.PAGES.size():
		_tabs.add_child(_tab_button(HelpText.PAGES[i], i))

	_pages = Control.new()
	box.add_child(_pages)
	window_input.connect(_on_window_input)


## Opens (or closes, if it's already open) the Help window in the middle of `area`,
## on the page it was last on. Text is rebuilt each time (the name may have changed).
func toggle(area: Rect2i) -> void:
	if visible:
		close()
		return
	_build_pages()
	_show_page(_page)
	size = Vector2i(_panel.get_combined_minimum_size().ceil())
	position = area.position + (area.size - size) / 2
	show()
	grab_focus()


func close() -> void:
	hide()


func page() -> int:
	return _page


func _show_page(i: int) -> void:
	_page = clampi(i, 0, HelpText.PAGES.size() - 1)
	for p in _pages.get_child_count():
		_pages.get_child(p).visible = p == _page
	(_tabs.get_child(_page) as Button).button_pressed = true


## One VBox per page, all in the same spot; the pages box is as tall as the
## tallest page. Labels get their width up front so wrapped text measures right.
func _build_pages() -> void:
	for c in _pages.get_children():
		_pages.remove_child(c)
		c.queue_free()
	_title.text = "%s help" % str(info.get("name", "Duizendpoot"))
	var tallest := 0.0
	var widest := 0.0
	for pg: Dictionary in HelpText.pages(info):
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		for line: Array in pg["lines"]:
			v.add_child(_line(str(line[0]), str(line[1])))
		_pages.add_child(v)
		var m := v.get_combined_minimum_size()
		tallest = maxf(tallest, m.y)
		widest = maxf(widest, m.x)
	_pages.custom_minimum_size = Vector2(maxf(widest, _tabs.get_combined_minimum_size().x), tallest)
	for c in _pages.get_children():
		(c as Control).size = _pages.custom_minimum_size


func _line(icon_path: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var w := TEXT_W
	if icon_path != "":
		var tr := TextureRect.new()
		tr.texture = _icon(icon_path)
		tr.custom_minimum_size = Vector2(ICON, ICON)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(tr)
	else:
		w += ICON + 8  # text-only lines use the icon column too
	var l := _label(text, 12, Color("#c8d2e0"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	l.size = Vector2(w, 0)  # so the wrapped height is known before layout
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


## The art at `path`; a strip of square frames (wider than tall) shows its first frame.
func _icon(path: String) -> Texture2D:
	var tex: Texture2D = load(path)
	if tex == null or tex.get_width() <= tex.get_height():
		return tex
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 0, tex.get_height(), tex.get_height())
	return at


func _tab_button(text: String, i: int) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color("#9aa7b8"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _tab_box(Color("#232c3c")))
	b.add_theme_stylebox_override("hover", _tab_box(Color("#2f3a4e")))
	b.add_theme_stylebox_override("pressed", _tab_box(Color("#3a4860")))
	b.add_theme_stylebox_override("hover_pressed", _tab_box(Color("#3a4860")))
	b.pressed.connect(func() -> void: _show_page(i))
	return b


func _tab_box(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	return sb


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## Drag by the title: Windows moves the window itself (no waiting, no jitter).
func _on_title_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		start_drag()


## Esc closes; Left/Right arrows change pages.
func _on_window_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_ESCAPE:
			close()
		KEY_LEFT:
			_show_page(_page - 1)
		KEY_RIGHT:
			_show_page(_page + 1)
