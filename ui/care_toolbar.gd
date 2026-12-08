class_name CareToolbar
extends Window
## Collapsible care toolbar to the right of the log home (design §4, plan Phase 4;
## moved to the right Dec 7 so the pet's way into the log is clear): Food,
## Sponge, Ball and Sleep. The tab on the left (next to the log) collapses it
## toward the home and opens it again (remembered in the save). An item on cooldown is
## dimmed, with a dark fill that drains as the cooldown runs out and the
## seconds left. Own small window; the whole bar is clickable.

## Left mouse pressed on a ready item (dragging it out comes in later steps).
signal item_pressed(item: String)
## Left mouse let go while this window has the mouse (Windows keeps sending
## mouse events here while a button that was pressed here is held).
signal mouse_released

## [item, care action ("" = not a care action), toolbar icon]
const ITEMS := [
	["food", "feed", "res://art/ui/icon_food.png"],
	["sponge", "clean", "res://art/ui/icon_sponge.png"],
	["ball", "play", "res://art/ui/icon_ball.png"],
	["sleep", "", "res://art/ui/icon_sleep.png"],
]
const PAD := 4     # screen px around each icon inside its slot
const EDGE := 3    # screen px of panel around the slots
const TAB_W := 14  # width of the collapse tab (screen px)
const BG := Color("#1b2230e6")
const BORDER := Color("#3d4b60")
const SLOT := Color("#2a3446")
const SLOT_HOVER := Color("#3a4860")
const ACTIVE := Color("#e8c547")

var state: GameState  # set by main before add_child
var icon_px := 32     # icon size on screen; set by main (32 x [pet] item_scale; not the pet size)
var gap := 4          # screen px between the toolbar and the home

var _canvas: Control
var _icons := {}
var _font: Font
var _slot := 40
var _open := true
var _hover := -1
var _home := Rect2i()
var _busy := {}  # item -> true while it is out on the desktop
var _active := {}  # item -> true while it's "on" (Sleep while asleep): outlined


func _init() -> void:
	title = "Duizendpoot care"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true


func _ready() -> void:
	_slot = icon_px + 2 * PAD
	_open = state.toolbar_open
	_font = ThemeDB.fallback_font
	for it in ITEMS:
		_icons[it[0]] = load(it[2])
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_bar)
	add_child(_canvas)
	window_input.connect(_on_window_input)
	mouse_exited.connect(func() -> void: _hover = -1)


func _process(_delta: float) -> void:
	if visible:
		_canvas.queue_redraw()  # cooldown countdowns


# ---------------------------------------------------------------- public

## Sits just right of the home, bottoms lined up. Call again when the home moves.
func place(home_rect: Rect2i) -> void:
	_home = home_rect
	var s := _bar_size()
	size = s
	position = Vector2i(home_rect.end.x + gap, home_rect.end.y - s.y)
	mouse_passthrough_polygon = PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0),
		Vector2(s), Vector2(0, s.y)])


## Width when open (screen px), plus the gap to the home: the room it needs
## right of the log.
func open_width() -> int:
	return TAB_W + ITEMS.size() * _slot + EDGE + gap


func set_open(open: bool) -> void:
	_open = open
	state.toolbar_open = open
	_hover = -1
	place(_home)


## Is the item usable now (not already out; care items off cooldown)?
func is_ready(item: String) -> bool:
	if _busy.get(item, false):
		return false
	var action := _action_of(item)
	return action == "" or state.care.is_ready(action, state.care_now())


## Dims an item while it's out on the desktop (so only one is out at a time).
func set_busy(item: String, on: bool) -> void:
	_busy[item] = on


## Outlines an item while it's switched on (Sleep: asleep or on the way to bed;
## pressing it again wakes the pet).
func set_active(item: String, on: bool) -> void:
	_active[item] = on


## Centre of an item's slot on screen (where dragged items come from / go back to).
func slot_center(item: String) -> Vector2:
	for i in ITEMS.size():
		if ITEMS[i][0] == item:
			return Vector2(position) + _slot_rect(i).get_center()
	return Vector2(position) + Vector2(size) / 2.0


# ---------------------------------------------------------------- layout

func _bar_size() -> Vector2i:
	var w := TAB_W + (ITEMS.size() * _slot + EDGE if _open else 0)
	return Vector2i(w, _slot + 2 * EDGE)


func _slot_rect(i: int) -> Rect2:
	return Rect2(TAB_W + i * _slot, EDGE, _slot, _slot)


func _slot_at(p: Vector2) -> int:
	if not _open:
		return -1
	for i in ITEMS.size():
		if _slot_rect(i).has_point(p):
			return i
	return -1


func _action_of(item: String) -> String:
	for it in ITEMS:
		if it[0] == item:
			return it[1]
	return ""


# ---------------------------------------------------------------- drawing

func _draw_bar() -> void:
	var s := Vector2(size)
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), BG)
	_canvas.draw_rect(Rect2(Vector2.ONE, s - Vector2(2, 2)), BORDER, false, 2.0)
	# Tab arrow: points toward the home (left: collapse) when open, away (open) when collapsed.
	var c := Vector2(TAB_W / 2.0 + 1, s.y / 2.0)
	var d := -1.0 if _open else 1.0
	_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-3 * d, -5),
		c + Vector2(3 * d, 0), c + Vector2(-3 * d, 5)]), Color("#9aa7b8"))
	if not _open:
		return
	var now := state.care_now()
	for i in ITEMS.size():
		var item: String = ITEMS[i][0]
		var action: String = ITEMS[i][1]
		var r := _slot_rect(i)
		_canvas.draw_rect(r.grow(-2), SLOT_HOVER if i == _hover else SLOT)
		if _active.get(item, false):
			_canvas.draw_rect(r.grow(-3), ACTIVE, false, 2.0)
		var icon_r := Rect2(r.position + Vector2(PAD, PAD), Vector2(icon_px, icon_px))
		var frac := 0.0 if action == "" else state.care.cooldown_fraction(action, now)
		var dim: bool = frac > 0.0 or bool(_busy.get(item, false))
		_canvas.draw_texture_rect(_icons[item], icon_r, false,
			Color(1, 1, 1, 0.35) if dim else Color.WHITE)
		if frac > 0.0:
			var h := icon_r.size.y * frac
			_canvas.draw_rect(Rect2(icon_r.position.x, icon_r.end.y - h, icon_r.size.x, h),
				Color(0, 0, 0, 0.45))
			var left := ceili(state.care.cooldown_left(action, now))
			_canvas.draw_string(_font, Vector2(icon_r.position.x, icon_r.get_center().y + 5),
				str(left), HORIZONTAL_ALIGNMENT_CENTER, icon_r.size.x, 13, Color.WHITE)


# ---------------------------------------------------------------- input

func _on_window_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		_hover = _slot_at(mm.position)
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not mb.pressed:
		mouse_released.emit()
		return
	if mb.position.x < TAB_W:
		set_open(not _open)
		return
	var i := _slot_at(mb.position)
	if i >= 0 and is_ready(ITEMS[i][0]):
		item_pressed.emit(ITEMS[i][0])
