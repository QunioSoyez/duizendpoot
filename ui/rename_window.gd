class_name RenameWindow
extends Window
## Tray "Rename" (design §9 Round 6, pulled into Phase 6): a small name box.
## Enter or OK saves (max 16 characters, spaces trimmed, blank keeps the old name);
## Esc or Cancel closes without changing anything.

var state: GameState  # set by main before add_child

var _panel: PanelContainer
var _edit: LineEdit


func _init() -> void:
	title = "Rename Duizendpoot"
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
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	var l := Label.new()
	l.text = "Name your pet"
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(l)
	_edit = LineEdit.new()
	_edit.max_length = GameState.NAME_MAX
	_edit.custom_minimum_size = Vector2(190, 0)
	_edit.text_submitted.connect(func(_t: String) -> void: _ok())
	box.add_child(_edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	row.add_child(cancel)
	var ok := Button.new()
	ok.text = "OK"
	ok.pressed.connect(_ok)
	row.add_child(ok)
	window_input.connect(_on_window_input)


## Opens the box in the middle of the work area with the current name selected.
func open(area: Rect2i) -> void:
	_edit.text = state.pet_name
	size = Vector2i(_panel.get_combined_minimum_size().ceil())
	position = area.position + (area.size - size) / 2
	show()
	grab_focus()
	_edit.grab_focus()
	_edit.select_all()


func close() -> void:
	hide()


func _ok() -> void:
	state.rename(_edit.text)
	hide()


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
