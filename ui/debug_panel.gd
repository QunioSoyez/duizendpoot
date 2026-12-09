class_name DebugPanel
extends Window
## Dev-only debug panel (plan Phase 3), opened from the tray in debug builds.
## Speeds up time, sets meters/XP/form, adds or removes a segment, simulates
## time away, saves now, or resets to a brand-new pet.

const SPEEDS := [1.0, 10.0, 100.0]

signal play_evolution  # "Play evolution": main hands it to GrowthFlow
signal say_hello  # "Hello banner": main shows the first-start banner again

var state: GameState  # set by main before add_child

var _sliders := {}  # meter name -> HSlider
var _values := {}   # meter name -> Label showing its number
var _happy: Label
var _xp_edit: LineEdit  # plain text box: a SpinBox drops typed text whenever the panel re-lays out
var _status: Label


func _init() -> void:
	title = "Duizendpoot debug"
	always_on_top = true
	size = Vector2i(380, 550)
	close_requested.connect(hide)


func _ready() -> void:
	_build()
	state.meters_changed.connect(refresh)
	state.xp_changed.connect(_on_xp_changed)
	_xp_edit.text = str(state.xp)
	refresh()


func refresh() -> void:
	if state == null or _status == null:
		return
	for n in Meters.NAMES:
		var s: HSlider = _sliders[n]
		s.set_value_no_signal(state.meters.get_meter(n))
		s.tooltip_text = "%.1f" % state.meters.get_meter(n)
		(_values[n] as Label).text = "%.1f" % state.meters.get_meter(n)
	var md := state.mood
	_happy.text = "Happiness (average): %.1f · care XP today %d/%d\nMood: %s" % [
		state.meters.happiness(), state.care.xp_today, state.care.daily_xp_cap,
		Mood.KIND_NAMES[md.pick(state.meters)]]
	var xm := state.xp_math
	var f := state.form()
	_status.text = "XP %d · form %d · segment %d/%d%s · speed %dx" % [state.xp, f,
		state.segments(), xm.segments_per_form[f],
		" (fully grown)" if xm.is_fully_grown(state.xp) else
		(" (evolve-ready)" if state.evolve_ready else ""), int(state.time_scale)]


## XP changed (here or from the segment/form buttons, reset): show it in the box.
func _on_xp_changed(xp: int) -> void:
	_xp_edit.text = str(xp)


## Enter or Set: apply the typed XP (clamped to 0..max). Bad input shows the current XP again.
func _apply_xp_text() -> void:
	var t := _xp_edit.text.strip_edges()
	if t.is_valid_int():
		state.set_xp(t.to_int())
	_xp_edit.text = str(state.xp)


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	_status = Label.new()
	box.add_child(_status)

	# Time speed
	var speed_row := _row(box, "Time speed")
	var group := ButtonGroup.new()
	for sp in SPEEDS:
		var b := Button.new()
		b.text = "%dx" % int(sp)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = is_equal_approx(sp, state.time_scale)
		b.pressed.connect(func() -> void:
			state.time_scale = sp
			refresh())
		speed_row.add_child(b)

	# Meters
	box.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for n in Meters.NAMES:
		var l := Label.new()
		l.text = n.capitalize()
		l.custom_minimum_size = Vector2(90, 0)
		grid.add_child(l)
		var s := HSlider.new()
		s.max_value = 100
		s.step = 1
		s.custom_minimum_size = Vector2(200, 0)
		s.value_changed.connect(func(v: float) -> void: state.set_meter(n, v))
		grid.add_child(s)
		_sliders[n] = s
		var num := Label.new()
		num.custom_minimum_size = Vector2(44, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(num)
		_values[n] = num
	_happy = Label.new()
	box.add_child(_happy)

	# XP, segments, forms
	box.add_child(HSeparator.new())
	var xp_row := _row(box, "XP")
	_xp_edit = LineEdit.new()
	_xp_edit.placeholder_text = "0-%d" % state.xp_math.max_xp
	_xp_edit.custom_minimum_size = Vector2(110, 0)
	_xp_edit.text_submitted.connect(func(_t: String) -> void: _apply_xp_text())
	xp_row.add_child(_xp_edit)
	_button(xp_row, "Set", _apply_xp_text)
	var seg_row := _row(box, "Segment")
	_button(seg_row, "− segment", func() -> void: state.lose_segments(1))
	_button(seg_row, "+ segment", func() -> void: state.plus_segment())
	var form_row := _row(box, "Form")
	for f in state.xp_math.form_count():
		_button(form_row, "Form %d" % f, func() -> void: state.set_xp(state.xp_math.xp_for(f, 0)))
	_button(form_row, "Full", func() -> void: state.set_xp(state.xp_math.max_xp))
	var evo_row := _row(box, "Evolve")
	_button(evo_row, "Evolve ready", func() -> void: state.make_evolve_ready())
	_button(evo_row, "Play evolution", func() -> void: play_evolution.emit())

	# Care actions without the toolbar (cooldowns and the daily XP cap still apply)
	box.add_child(HSeparator.new())
	var care_row := _row(box, "Care")
	for a in Care.ACTIONS:
		_button(care_row, a.capitalize(), func() -> void:
			if not state.do_care(a):
				print("Care: %s on cooldown (%.0f s left)" % [a,
					state.care.cooldown_left(a, state.care_now())]))

	# Time away, save, reset
	box.add_child(HSeparator.new())
	var away_row := _row(box, "Away")
	_button(away_row, "+1 h", func() -> void: state.catch_up(3600.0))
	_button(away_row, "+8 h", func() -> void: state.catch_up(8 * 3600.0))
	_button(away_row, "+24 h", func() -> void: state.catch_up(24 * 3600.0))
	# Past the 3 free days (one absence each): +4 d = 1 segment lost, +7 d = 4.
	_button(away_row, "+4 d", func() -> void: state.catch_up(4 * 24 * 3600.0))
	_button(away_row, "+7 d", func() -> void: state.catch_up(7 * 24 * 3600.0))
	var save_row := _row(box, "Save")
	_button(save_row, "Save now", func() -> void:
		state.save_now()
		print("Saved: ", ProjectSettings.globalize_path(state.store.path)))
	_button(save_row, "Reset pet", func() -> void: state.reset_pet())
	_button(save_row, "Hello banner", func() -> void: say_hello.emit())


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # clicking a button never pulls focus out of the XP box
	b.pressed.connect(on_press)
	parent.add_child(b)
