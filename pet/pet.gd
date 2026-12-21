class_name Pet
extends Window
## The pet lives in its own small borderless, transparent, always-on-top window
## that moves with it (design §4). The window is sized to the body, and its
## clickable shape follows the body, so clicks everywhere else go to the desktop.
##
## Behavior: wanders the primary monitor; chases the mouse while the mouse is
## moving; left-drag picks it up; a quick left-click (no drag) emits `clicked`
## (opens the meters panel); right-click toggles chasing.
## Body (trail-follow): segments keep their side-by-side spacing, and each one's
## height trails the head's path, so the body ripples over "slopes". Turning
## around flips the whole pet after a short pause.

signal chase_changed(on: bool)
signal clicked
signal reached_goal   # got to the point given to go_to()
signal drag_started   # picked up with the mouse
signal drag_ended     # let go after being picked up
signal rubbed         # the mouse rubbed back and forth over it (no button held)
signal entered_home   # crawled all the way into the log (now hidden inside)
signal left_home      # all the way out of the log and walking about again
signal home_cancelled # picked up on its way to the log

## Clickable shape just outside any window: nothing in the window takes clicks (or is
## drawn). mouse_passthrough on its own only lets clicks through to our OWN windows on
## Windows, not to the desktop or other apps.
const NO_CLICK_SHAPE: PackedVector2Array = [Vector2(-3, -3), Vector2(-2, -3), Vector2(-2, -2),
	Vector2(-3, -2)]
const CLICK_SLOP := 4.0  # screen px the mouse may move during a click before it counts as a drag

enum State { WANDER, CHASE, TURN, DRAG }
## Going in and out of the log (Phase 5). NONE = not involved with the log.
## APPROACH: walking to line up left of the hole; TURN: turning to face it;
## CRAWL_IN / CRAWL_OUT: going through the hole, pieces past it hidden;
## INSIDE: hidden in the log; SETTLE: out, stepping back into its roam area.
enum HomeStep { NONE, APPROACH, TURN, CRAWL_IN, INSIDE, CRAWL_OUT, SETTLE }

const MARGIN := 2  # art px of empty space around the body inside the window

var tuning: ConfigFile  # set by main before add_child
var start_form := 0     # set by main before add_child (from the save's XP)
var start_grown := 0
var start_scale := 0     # set by main before add_child (pet size; 0 = tuning [pet] scale)
var chase_on := true
var state := State.WANDER
var rig: PetRig
var busy := false  # doing something in place (eating, bath): stands still
var hovered := false  # mouse over the pet with no button held (stands still to be petted)
var sleeping := false  # asleep: stands still, slow breathing, no leg shuffle or blinking
var tired := false  # Energy low (Phase 5): walks slower ([tired] speed_factor), never chases
var playful := true  # Fun high (Phase 5): only chases the mouse while playful (and chase_on)
var home_step := HomeStep.NONE

var _scale := 2
var _form := 0
var _grown := 0
var _facing := -1            # -1 = head on the left (as drawn), 1 = head on the right
var _anchor := Vector2.ZERO  # head centre in SCREEN px; this is what moves
var _vel := Vector2.ZERO
var _area := Rect2i()        # primary monitor work area
var _win_size := Vector2i.ONE
var _origin := Vector2.ZERO  # rig (0,0) in the window when facing left (art px)
var _t := 0.0
var _layout_timer := 0.0
var _last_mouse := Vector2.ZERO
var _mouse_moved_at := -1000.0
var _grab := Vector2.ZERO
var _press_mouse := Vector2.ZERO
var _drag_moved := false
var _turn_left := 0.0
var _target := Vector2.ZERO
var _has_target := false
var _rest_left := 0.0
var _busy_why := {}  # reasons it's busy; busy until all are cleared
var _rub_prev_x := 0.0
var _rub_dir := 0
var _rub_run := 0.0
var _rub_strokes := 0
var _rub_last := 0.0
var _rub_stroke_px := 12.0
var _rub_need := 4
var _rub_gap := 0.6
var _goal := Vector2.ZERO  # go_to() point (head centre, screen px)
var _has_goal := false
var _goal_speed := -1.0  # go_to() speed; <= 0 = chase speed
var _leg_clock := 0.0
var _blink_left := 3.0
var _shape := PackedVector2Array()
# Trail: head y recorded against distance walked, so each piece can take the
# height the head had when it was that far back.
var _travel := 0.0
var _hist_s := PackedFloat32Array()
var _hist_y := PackedFloat32Array()

# Tuning values (read once in _ready).
var _wander_speed := 45.0
var _chase_speed := 110.0
var _accel := 160.0
var _slow_radius := 60.0
var _idle_speed := 8.0
var _flip_speed := 20.0
var _back_speed := 45.0  # backing up to a spot under its own body (see _flip_helps)
var _turn_pause := 0.25
var _rest_min := 1.0
var _rest_max := 4.0
var _min_distance := 120.0
var _max_dy := 220.0
var _edge_margin := 0.0
var _chase_idle := 4.0
var _stop_distance := 40.0
var _leg_step := 1
var _walk_fps := 10.0
var _max_step := 2
var _max_offset := 10
var _bob_amp := 1
var _bob_speed := 12.0
var _bob_phase := 0.9
var _breathe_amp := 1
var _breathe_speed := 3.0
var _breathe_phase := 0.6
var _fidget_min := 2.0
var _fidget_max := 5.0
var _fidget_frames := 6.0
var _fidget_left := 2.0
var _fidget_end := -1.0  # leg clock value where the current leg shuffle stops
var _blink_min := 2.5
var _blink_max := 6.0
var _outline_shape := true
var _click_pad := 2.0
var _layout_seconds := 2.0
var _door := Vector2.ZERO        # hole centre on screen (from Home.door_position())
var _home_walk := 70.0
var _home_crawl := 35.0
var _home_turn_left := 0.0
var _home_after_turn := HomeStep.APPROACH
var _tired_factor := 0.5


func _init() -> void:
	title = "Duizendpoot"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unresizable = true
	unfocusable = true  # never steals focus, never gets a taskbar button


func _ready() -> void:
	_read_tuning()
	rig = PetRig.new()
	add_child(rig)
	window_input.connect(_on_window_input)
	_read_area()
	_anchor = Vector2(_area.position) + Vector2(_area.size) / 2.0
	_last_mouse = Vector2(DisplayServer.mouse_get_position())
	_rebuild()


# ---------------------------------------------------------------- public

## Form and grown segments (on top of the base body). Rebuilds the body and
## resizes the window only when something changed.
func set_body(form: int, grown: int) -> void:
	if form == _form and grown == _grown:
		return
	_form = form
	_grown = grown
	_rebuild()


## The pet window on screen, and the area it may roam (primary work area).
func screen_rect() -> Rect2i:
	return Rect2i(position, size)


func roam_area() -> Rect2i:
	return _area


## Walks the head centre to a screen point, then emits reached_goal. Speed in
## screen px/s (<= 0 = chase speed). Beats wandering and chasing the mouse.
## Safe to call every frame to follow something that moves.
func go_to(p: Vector2, speed := -1.0) -> void:
	if home_step != HomeStep.NONE:
		return  # busy with the log; nothing gets queued for when it comes out
	_goal = p
	_has_goal = true
	_goal_speed = speed
	_rest_left = 0.0


func cancel_goal() -> void:
	_has_goal = false


## Busy: stands still where it is (legs rest); doesn't wander or chase.
## Each reason ("eat", "bath", ...) is set and cleared on its own.
func set_busy(on: bool, why := "care") -> void:
	if on:
		_busy_why[why] = true
		_vel = Vector2.ZERO
	else:
		_busy_why.erase(why)
	busy = not _busy_why.is_empty()


## Asleep (or awake again): stands still with the sleep face, breathing slowly.
func set_sleeping(on: bool) -> void:
	sleeping = on
	set_busy(on, "sleep")
	rig.set_rest("sleep" if on else "idle")


## Tired (Energy low): walks at [tired] speed_factor and doesn't chase the mouse.
## Log trips keep their own speeds.
func set_tired(on: bool) -> void:
	if on != tired:
		print("Pet: ", "tired" if on else "not tired any more")
	tired = on


## Playful (Fun high): chases the mouse while it moves, if chasing is switched on
## (right-click / tray = master switch).
func set_playful(on: bool) -> void:
	if on != playful:
		print("Pet: ", "playful" if on else "not playful (won't chase)")
	playful = on


## Is a screen point over the pet's body (its clickable shape)?
func is_over(p: Vector2) -> bool:
	var local := p - Vector2(position)
	if not Rect2(Vector2.ZERO, Vector2(size)).has_point(local):
		return false
	if _shape.size() < 3:
		return true
	return Geometry2D.is_point_in_polygon(local, _shape)


## Head centre on screen.
func head_position() -> Vector2:
	return _anchor


## A point dy screen px above the head centre, for bubbles, icons and banners.
## The offsets are tuned at 2x; at a bigger pet size the point goes up with the
## head's extra height, so nothing sits on the face.
func over_head(dy: float) -> Vector2:
	var lift := rig.head_size().y / 2.0 * (_scale - 2) if _scale > 2 else 0.0
	return _anchor + Vector2(0, -dy - lift)


## Pet size on screen (x art px).
func pet_scale() -> int:
	return _scale


## Tray "Pet size" (Phase 7): resizes the same window in place (head stays put).
func set_scale(px: int) -> void:
	px = maxi(1, px)
	if px == _scale:
		return
	_scale = px
	_rebuild()


## A point along the body on screen: 0 = head centre, 1 = tail (the body is
## drawn level with the head; the small bob is ignored).
func body_point(t: float) -> Vector2:
	var d := rig.piece_distance(rig.piece_count() - 1) * _scale * clampf(t, 0.0, 1.0)
	return _anchor + Vector2(-_facing * d, 0)


## The tail end on screen.
func tail_position() -> Vector2:
	return body_point(1.0)


## How far from an item the head centre stops to reach it with its mouth (screen px).
func mouth_reach() -> float:
	return rig.head_center().x * _scale


## Where something held in the mouth goes (screen px): in front of the head.
func mouth_position() -> Vector2:
	return _anchor + Vector2(_facing * mouth_reach(), 0)


## Plays a head animation if its art is real (placeholders stay on idle).
func play_head(anim: String) -> void:
	rig.play_head(anim)


## Walks to the log, lines up left of the hole and crawls in (head first).
## Emits entered_home once it's all the way inside.
func enter_home(door: Vector2) -> void:
	if home_step != HomeStep.NONE:
		return
	_door = door
	_has_goal = false
	_has_target = false
	hovered = false
	_vel = Vector2.ZERO
	if state != State.DRAG:
		state = State.WANDER
	home_step = HomeStep.APPROACH
	print("Home: heading to the log")


## Crawls out of the hole (head first, facing left), then steps back into the
## roam area and emits left_home. Only from INSIDE.
func leave_home(door: Vector2) -> void:
	if home_step != HomeStep.INSIDE:
		return
	_door = door
	_set_facing(-1)
	_anchor = Vector2(door.x + rig.head_center().x * _scale + 1.0, door.y)
	_vel = Vector2.ZERO
	_reset_trail()
	rig.visible = true
	mouse_passthrough = false
	home_step = HomeStep.CRAWL_OUT
	print("Home: coming out")


## Calls off a trip to the log while it's still walking there (not once it has
## started crawling in). Returns true if it did. Doesn't emit home_cancelled.
func cancel_home() -> bool:
	if home_step != HomeStep.APPROACH and home_step != HomeStep.TURN:
		return false
	home_step = HomeStep.NONE
	rig.show_all_pieces()
	_vel = Vector2.ZERO
	if state != State.DRAG:
		state = State.WANDER
	_rest_left = randf_range(_rest_min, _rest_max)
	print("Home: trip cancelled")
	return true


## Busy with the log (going in, inside, or coming out).
func in_home() -> bool:
	return home_step != HomeStep.NONE


func is_inside() -> bool:
	return home_step == HomeStep.INSIDE


func set_chase(on: bool) -> void:
	chase_on = on
	print("Chase mouse: ", on)
	chase_changed.emit(on)


# ---------------------------------------------------------------- setup

func _cfg(section: String, key: String, default: Variant) -> Variant:
	if tuning == null:
		return default
	return tuning.get_value(section, key, default)


func _read_tuning() -> void:
	_scale = start_scale if start_scale > 0 else maxi(1, int(_cfg("pet", "scale", 2)))
	_form = start_form
	_grown = start_grown
	_wander_speed = float(_cfg("movement", "wander_speed", _wander_speed))
	_chase_speed = float(_cfg("movement", "chase_speed", _chase_speed))
	_accel = float(_cfg("movement", "accel", _accel))
	_slow_radius = maxf(1.0, float(_cfg("movement", "slow_radius", _slow_radius)))
	_idle_speed = float(_cfg("movement", "idle_speed", _idle_speed))
	_flip_speed = float(_cfg("movement", "flip_speed", _flip_speed))
	_back_speed = float(_cfg("movement", "back_speed", _back_speed))
	_turn_pause = float(_cfg("movement", "turn_pause", _turn_pause))
	_rest_min = float(_cfg("wander", "rest_min", _rest_min))
	_rest_max = float(_cfg("wander", "rest_max", _rest_max))
	_min_distance = float(_cfg("wander", "min_distance", _min_distance))
	_max_dy = float(_cfg("wander", "max_dy", _max_dy))
	_edge_margin = float(_cfg("wander", "edge_margin", _edge_margin))
	_chase_idle = float(_cfg("chase", "idle_seconds", _chase_idle))
	_stop_distance = float(_cfg("chase", "stop_distance", _stop_distance))
	chase_on = bool(_cfg("chase", "enabled", true))
	_leg_step = int(_cfg("body", "leg_phase_step", _leg_step))
	_walk_fps = float(_cfg("body", "walk_fps", _walk_fps))
	_max_step = int(_cfg("body", "max_step", _max_step))
	_max_offset = int(_cfg("body", "max_offset", _max_offset))
	_bob_amp = int(_cfg("body", "bob_amp", _bob_amp))
	_bob_speed = float(_cfg("body", "bob_speed", _bob_speed))
	_bob_phase = float(_cfg("body", "bob_phase", _bob_phase))
	_breathe_amp = int(_cfg("body", "breathe_amp", _breathe_amp))
	_breathe_speed = float(_cfg("body", "breathe_speed", _breathe_speed))
	_breathe_phase = float(_cfg("body", "breathe_phase", _breathe_phase))
	_fidget_min = float(_cfg("body", "fidget_min", _fidget_min))
	_fidget_max = float(_cfg("body", "fidget_max", _fidget_max))
	_fidget_frames = float(_cfg("body", "fidget_frames", _fidget_frames))
	_rub_stroke_px = float(_cfg("rub", "stroke_px", _rub_stroke_px))
	_rub_need = int(_cfg("rub", "strokes", _rub_need))
	_rub_gap = float(_cfg("rub", "gap", _rub_gap))
	_blink_min = float(_cfg("body", "blink_min", _blink_min))
	_blink_max = float(_cfg("body", "blink_max", _blink_max))
	_outline_shape = str(_cfg("window", "click_shape", "outline")) != "box"
	_click_pad = float(_cfg("window", "click_pad", _click_pad))
	_layout_seconds = float(_cfg("window", "layout_seconds", _layout_seconds))
	_home_walk = float(_cfg("home", "walk_speed", _home_walk))
	_home_crawl = float(_cfg("home", "crawl_speed", _home_crawl))
	_tired_factor = clampf(float(_cfg("tired", "speed_factor", _tired_factor)), 0.1, 1.0)


func _read_area() -> void:
	var fresh := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	if fresh != _area:
		_area = fresh
		print("Pet area (primary work area): ", _area)


## Builds the body for the current form + segments, then sizes the window to it.
## The head stays where it is on screen.
func _rebuild() -> void:
	rig.build(_form, 0)  # loads form.json so max_grown is known
	_grown = clampi(_grown, 0, rig.max_grown)
	rig.build(_form, rig.base_segments + _grown)
	var flat := rig.flat_rect()
	var pad_y := _max_offset + _wiggle_amp() + MARGIN
	var win_art := Vector2(flat.size.x + 2 * MARGIN, flat.size.y + 2 * pad_y)
	_origin = Vector2(MARGIN - flat.position.x, pad_y - flat.position.y)
	_win_size = Vector2i((win_art * _scale).ceil())
	size = _win_size
	_apply_facing()
	_reset_trail()
	_shape = PackedVector2Array()
	_place_window()
	print("Pet built: form %d, %d + %d segments, window %s" % [_form,
		rig.base_segments, _grown, _win_size])


## Most the body moves up/down from bobbing or idle breathing (art px).
func _wiggle_amp() -> int:
	return maxi(_bob_amp, _breathe_amp)


## Faces a way without turning around: the head stays put and the body swaps
## sides (used while hidden, e.g. before crawling out).
func _set_facing(f: int) -> void:
	if f == _facing:
		return
	_facing = f
	_apply_facing()
	_reset_trail()
	_shape = PackedVector2Array()


func _apply_facing() -> void:
	if _facing < 0:
		rig.scale = Vector2(_scale, _scale)
		rig.position = _origin * _scale
	else:
		rig.scale = Vector2(-_scale, _scale)
		rig.position = Vector2(_win_size.x - _origin.x * _scale, _origin.y * _scale)


## Art point (rig space) -> window px.
func _to_win(p: Vector2) -> Vector2:
	return rig.position + rig.scale * p


func _head_local() -> Vector2:
	return _to_win(rig.head_center())


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	_layout_timer += delta
	if _layout_timer >= _layout_seconds:
		_layout_timer = 0.0
		_read_area()

	var mouse := Vector2(DisplayServer.mouse_get_position())
	if mouse.distance_squared_to(_last_mouse) > 4.0:
		_last_mouse = mouse
		_mouse_moved_at = _t

	if home_step != HomeStep.NONE and state != State.DRAG:
		_home_process(delta)
		_place_window()
		_animate(delta)
		return

	match state:
		State.DRAG:
			if not _drag_moved and mouse.distance_to(_press_mouse) > CLICK_SLOP:
				_drag_moved = true
			if _drag_moved:
				_anchor = mouse + _grab
			_vel = Vector2.ZERO
		State.TURN:
			_turn_left -= delta
			if _turn_left <= 0.0:
				_flip()
				state = State.WANDER
		_:
			_check_rub(mouse)
			_steer(delta, mouse)

	_clamp_to_area()
	_place_window()
	_animate(delta)


func _steer(delta: float, mouse: Vector2) -> void:
	if busy or (hovered and not _has_goal):
		state = State.WANDER
		_vel = Vector2.ZERO
		return
	var chasing := chase_on and playful and not tired and not _has_goal and _t - _mouse_moved_at < _chase_idle
	var pace := _tired_factor if tired else 1.0
	state = State.CHASE if chasing else State.WANDER
	var want := Vector2.ZERO
	var dest := _anchor  # where it's heading this frame
	if _has_goal:
		var r := _anchor_range()
		var g := _goal.clamp(r.position, r.end)  # a spot it can't fully reach: get as close as it can
		dest = g
		if _anchor.distance_to(g) <= 6.0:
			_has_goal = false
			reached_goal.emit()
		else:
			want = _arrive(g, (_goal_speed if _goal_speed > 0.0 else _chase_speed) * pace, 0.0)
	elif chasing:
		_has_target = false
		_rest_left = 0.0
		want = _arrive(mouse, _chase_speed, _stop_distance)
		dest = mouse
	elif _rest_left > 0.0:
		_rest_left -= delta
	else:
		if not _has_target:
			_target = _pick_wander_target()
			_has_target = true
		if _anchor.distance_to(_target) <= 6.0:
			_has_target = false
			_rest_left = randf_range(_rest_min, _rest_max)
		else:
			want = _arrive(_target, _wander_speed * pace, 0.0)
			dest = _target
	_vel = _vel.move_toward(want, _accel * delta)

	# Moving backwards (tail first)? Stop and turn around, unless the spot is under
	# its own body: then it backs up to it slowly instead.
	if _vel.x * _facing < -_flip_speed:
		if _flip_helps(dest.x):
			state = State.TURN
			_turn_left = _turn_pause
			_vel = Vector2.ZERO
			return
		_vel = _vel.limit_length(_back_speed)
	var step := _vel * delta
	_anchor += step
	_record_trail(step.length())


## Rub = the mouse over the body, no button held, moving left-right-left...
## Each change of direction after a stroke of at least stroke_px counts; enough
## strokes without a long pause emits rubbed.
func _check_rub(mouse: Vector2) -> void:
	hovered = DisplayServer.mouse_get_button_state() == 0 and is_over(mouse)
	var dx := mouse.x - _rub_prev_x
	_rub_prev_x = mouse.x
	if not hovered:
		_rub_strokes = 0
		_rub_run = 0.0
		return
	if _t - _rub_last > _rub_gap:
		_rub_strokes = 0
	if absf(dx) < 0.5:
		return
	var d := 1 if dx > 0.0 else -1
	if d == _rub_dir:
		_rub_run += absf(dx)
		return
	if _rub_run >= _rub_stroke_px:
		_rub_strokes += 1
		_rub_last = _t
		if _rub_strokes >= _rub_need:
			_rub_strokes = 0
			rubbed.emit()
	_rub_dir = d
	_rub_run = absf(dx)


## Velocity toward a point that eases off within slow_radius of the stop distance.
func _arrive(to: Vector2, top_speed: float, stop: float) -> Vector2:
	var d := to - _anchor
	var dist := d.length()
	if dist <= stop or dist < 0.01:
		return Vector2.ZERO
	var k := clampf((dist - stop) / _slow_radius, 0.15, 1.0)
	return d / dist * top_speed * k


func _pick_wander_target() -> Vector2:
	var r := _anchor_range()
	var p := _anchor
	for i in 12:
		p = Vector2(randf_range(r.position.x, r.end.x),
			clampf(_anchor.y + randf_range(-_max_dy, _max_dy), r.position.y, r.end.y))
		if p.distance_to(_anchor) >= _min_distance:
			break
	return p


## Would turning around put screen x in front of the head? Not if x is under the
## body: the window stays put and the body mirrors inside it, so the head lands at
## the other end with x behind it again, and it would turn forever (Phase 7 bug:
## food dropped on the pet, or the mouse over its body while chasing).
func _flip_helps(x: float) -> bool:
	var hl := _head_local()
	var other_head := _anchor.x - hl.x + float(_win_size.x) - hl.x
	return (x - other_head) * float(-_facing) > 0.0


func _flip() -> void:
	var win_pos := Vector2(position)
	_facing = -_facing
	_apply_facing()
	_anchor = win_pos + _head_local()  # window stays put; the body mirrors inside it
	_vel = Vector2.ZERO
	_reset_trail()
	_shape = PackedVector2Array()


## Where the head centre may go so the whole window stays on the primary screen.
func _anchor_range() -> Rect2:
	var hl := _head_local()
	var m := Vector2(_edge_margin, _edge_margin)
	var lo := Vector2(_area.position) + hl + m
	var hi := Vector2(_area.end) - (Vector2(_win_size) - hl) - m
	return Rect2(lo, (hi - lo).max(Vector2.ZERO))


func _clamp_to_area() -> void:
	var r := _anchor_range()
	var c := _anchor.clamp(r.position, r.end)
	if c.x != _anchor.x:
		_vel.x = 0.0
		_has_target = _has_target and state != State.WANDER
	if c.y != _anchor.y:
		_vel.y = 0.0
	_anchor = c


func _place_window() -> void:
	position = Vector2i((_anchor - _head_local()).round())
	if size != _win_size:
		size = _win_size  # Windows can resize a window behind our back; put it back


func _animate(delta: float) -> void:
	var speed := _vel.length()
	var walking := speed > _idle_speed
	var held := state == State.DRAG and _drag_moved
	var resting := not walking and not held
	if held:
		_leg_clock += delta * _walk_fps * 1.5  # legs wiggle while held
	elif walking:
		_leg_clock += delta * _walk_fps * clampf(speed / _wander_speed, 0.5, 2.5)
	else:
		# Resting: now and then the legs shuffle (one slow ripple down the body).
		_fidget_left -= delta
		if _fidget_left <= 0.0 and not sleeping:
			_fidget_left = randf_range(_fidget_min, _fidget_max)
			_fidget_end = _leg_clock + _fidget_frames
		if _leg_clock < _fidget_end:
			_leg_clock = minf(_leg_clock + delta * _walk_fps * 0.6, _fidget_end)
	var fidgeting := resting and _leg_clock < _fidget_end
	rig.set_legs(_leg_clock, walking or held or fidgeting, _leg_step)

	var offsets := _body_offsets()
	_update_piece_visibility()
	_update_click_shape(offsets)
	if walking:
		for k in offsets.size():
			offsets[k] += roundi(sin(_t * _bob_speed - k * _bob_phase) * _bob_amp)
	elif resting and _breathe_amp > 0:
		# Slow "breathing" wave down the body so it never looks frozen.
		var bs := _breathe_speed * (0.5 if sleeping else 1.0)  # slower breathing asleep
		for k in offsets.size():
			offsets[k] += roundi(sin(_t * bs - k * _breathe_phase) * _breathe_amp)
	rig.apply_pose(offsets)

	_blink_left -= delta
	if _blink_left <= 0.0:
		_blink_left = randf_range(_blink_min, _blink_max)
		if rig.head.animation == &"head_idle" and not sleeping:
			rig.play_head("blink")


# ---------------------------------------------------------------- log home

func _home_process(delta: float) -> void:
	hovered = false
	match home_step:
		HomeStep.APPROACH:
			var stage := _stage_point()
			var dx := stage.x - _anchor.x
			if absf(dx) > 8.0 and signf(dx) != float(_facing):
				_start_home_turn(HomeStep.APPROACH)
			elif _home_move(stage, _home_walk, delta):
				if _facing > 0:
					home_step = HomeStep.CRAWL_IN
				else:
					_start_home_turn(HomeStep.CRAWL_IN)
		HomeStep.TURN:
			_home_turn_left -= delta
			if _home_turn_left <= 0.0:
				_flip()
				home_step = _home_after_turn
		HomeStep.CRAWL_IN:
			_home_crawl_step(1.0, delta)
			if _piece_screen_rect(rig.piece_count() - 1).position.x >= _door.x:
				home_step = HomeStep.INSIDE
				_vel = Vector2.ZERO
				rig.visible = false
				mouse_passthrough = true  # nothing to click while it's inside
				print("Home: inside the log")
				entered_home.emit()
		HomeStep.INSIDE:
			_vel = Vector2.ZERO
		HomeStep.CRAWL_OUT:
			_home_crawl_step(-1.0, delta)
			if _piece_screen_rect(rig.piece_count() - 1).end.x < _door.x - 2.0:
				home_step = HomeStep.SETTLE
		HomeStep.SETTLE:
			# Step a little further out, into the normal roam area.
			var r := _anchor_range()
			var g := Vector2(minf(_anchor.x, _door.x - 30.0), _anchor.y).clamp(r.position, r.end)
			if _home_move(g, _home_walk, delta):
				home_step = HomeStep.NONE
				rig.show_all_pieces()
				state = State.WANDER
				_rest_left = randf_range(_rest_min, _rest_max)
				print("Home: out and about")
				left_home.emit()


## Where the head lines up before crawling in: level with the hole, far enough
## left that the whole body fits outside after turning to face it.
func _stage_point() -> Vector2:
	if _facing > 0 and _anchor.x < _door.x - 20.0:
		return Vector2(_anchor.x, _door.y)  # already facing the hole: just line up
	return Vector2(_door.x - _win_size.x - 16.0, _door.y)


func _start_home_turn(then: HomeStep) -> void:
	home_step = HomeStep.TURN
	_home_after_turn = then
	_home_turn_left = _turn_pause
	_vel = Vector2.ZERO


## Walks the head straight toward a point (no roam-area limits). True once there.
func _home_move(to: Vector2, speed: float, delta: float) -> bool:
	var d := to - _anchor
	var dist := d.length()
	if dist <= 3.0:
		_vel = Vector2.ZERO
		return true
	_vel = d / dist * minf(speed, dist / maxf(delta, 0.001))
	var step := _vel * delta
	_anchor += step
	_record_trail(step.length())
	return false


## Crawls sideways through the hole (dir 1 = in, -1 = out), level with it.
func _home_crawl_step(dir: float, delta: float) -> void:
	_vel = Vector2(dir * _home_crawl, 0.0)
	var step := _vel * delta
	_anchor += step
	_anchor.y = move_toward(_anchor.y, _door.y, _home_crawl * delta)
	_record_trail(step.length())


## Piece k's frame on screen (unposed).
func _piece_screen_rect(k: int) -> Rect2:
	var r := rig.piece_rect(k, 0)
	var a := _to_win(r.position)
	var b := _to_win(r.end)
	return Rect2(Vector2(position) + a, b - a).abs()


## Crawling through the hole: pieces all the way past it are hidden. On Windows
## the clickable shape is also cut off at the hole (it clips drawing), so a
## piece that's half in shows only its outside half.
func _crawling() -> bool:
	return home_step == HomeStep.CRAWL_IN or home_step == HomeStep.CRAWL_OUT


func _update_piece_visibility() -> void:
	if not _crawling():
		return
	for k in rig.piece_count():
		rig.set_piece_visible(k, _piece_screen_rect(k).position.x < _door.x)


# ---------------------------------------------------------------- trail-follow body

func _reset_trail() -> void:
	_hist_s = PackedFloat32Array([_travel - 100000.0, _travel])
	_hist_y = PackedFloat32Array([_anchor.y, _anchor.y])


func _record_trail(step_len: float) -> void:
	if step_len <= 0.0:
		return
	_travel += step_len
	if _travel - _hist_s[_hist_s.size() - 1] >= 1.0:
		_hist_s.append(_travel)
		_hist_y.append(_anchor.y)
	# Forget what's further back than the tail needs (keep one entry past it).
	var keep_from := _travel - rig.piece_distance(rig.piece_count() - 1) * _scale - 8.0
	var cut := 0
	while cut + 1 < _hist_s.size() and _hist_s[cut + 1] < keep_from:
		cut += 1
	if cut > 0:
		_hist_s = _hist_s.slice(cut)
		_hist_y = _hist_y.slice(cut)


func _y_at(s: float) -> float:
	for i in range(_hist_s.size() - 1, -1, -1):
		if _hist_s[i] <= s:
			if i + 1 < _hist_s.size():
				var span := _hist_s[i + 1] - _hist_s[i]
				var f := (s - _hist_s[i]) / span if span > 0.0 else 0.0
				return lerpf(_hist_y[i], _hist_y[i + 1], f)
			return _hist_y[i]
	return _hist_y[0]


## Each piece's up/down offset (art px): the head's height when it was that far
## back, limited so neighbours never step more than max_step apart.
func _body_offsets() -> PackedInt32Array:
	var n := rig.piece_count()
	var out := PackedInt32Array()
	out.resize(n)
	var prev := 0
	for k in range(1, n):
		var back := rig.piece_distance(k) * _scale
		var raw := roundi((_y_at(_travel - back) - _anchor.y) / _scale)
		var dy := clampi(raw, prev - _max_step, prev + _max_step)
		dy = clampi(dy, -_max_offset, _max_offset)
		out[k] = dy
		prev = dy
	return out


# ---------------------------------------------------------------- clickable shape

## On Windows the clickable shape also clips drawing, so it must cover every
## drawn pixel: it's traced around the pieces' frames, padded for the bob.
## Only re-sent to Windows when it actually changes.
func _update_click_shape(offsets: PackedInt32Array) -> void:
	var pts: PackedVector2Array
	if home_step == HomeStep.INSIDE:
		pts = NO_CLICK_SHAPE  # hidden in the log: leave the desktop beside it clickable
	elif _outline_shape:
		pts = _outline(offsets, _click_pad + _wiggle_amp() * _scale)
	else:
		pts = PackedVector2Array([Vector2.ZERO, Vector2(_win_size.x, 0),
			Vector2(_win_size), Vector2(0, _win_size.y)])
	if _crawling():
		# Cut off at the hole: nothing past it is drawn or clickable.
		var cut := _door.x - float(position.x)
		for i in pts.size():
			pts[i].x = minf(pts[i].x, cut)
	if pts != _shape:
		_shape = pts
		mouse_passthrough_polygon = pts


func _outline(offsets: PackedInt32Array, pad: float) -> PackedVector2Array:
	var rects: Array[Rect2] = []
	var xs: Array[float] = []
	for k in rig.piece_count():
		var r := rig.piece_rect(k, offsets[k])
		var a := _to_win(r.position)
		var b := _to_win(r.end)
		var wr := Rect2(a, b - a).abs()
		rects.append(wr)
		xs.append(wr.position.x)
		xs.append(wr.end.x)
	xs.sort()
	# One column per gap between frame edges: top = highest frame top there,
	# bottom = lowest frame bottom. Walk the tops left to right, bottoms back.
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in xs.size() - 1:
		var x0 := xs[i]
		var x1 := xs[i + 1]
		if x1 - x0 < 0.5:
			continue
		var mid := (x0 + x1) / 2.0
		var y_top := INF
		var y_bot := -INF
		for wr in rects:
			if wr.position.x <= mid and mid <= wr.end.x:
				y_top = minf(y_top, wr.position.y)
				y_bot = maxf(y_bot, wr.end.y)
		if y_top == INF:
			continue
		top.append(Vector2(x0, y_top - pad))
		top.append(Vector2(x1, y_top - pad))
		bottom.append(Vector2(x0, y_bot + pad))
		bottom.append(Vector2(x1, y_bot + pad))
	if top.is_empty():
		return PackedVector2Array()
	var last := top.size() - 1
	top[0] = top[0] - Vector2(pad, 0)
	bottom[0] = bottom[0] - Vector2(pad, 0)
	top[last] = top[last] + Vector2(pad, 0)
	bottom[last] = bottom[last] + Vector2(pad, 0)
	bottom.reverse()
	var all := top + bottom
	var lim := Vector2(_win_size)
	var out := PackedVector2Array()
	for p in all:
		var q := p.clamp(Vector2.ZERO, lim).round()
		if out.is_empty() or out[out.size() - 1] != q:
			out.append(q)
	return out


# ---------------------------------------------------------------- input

func _on_window_input(event: InputEvent) -> void:
	# Only clicks inside the clickable shape reach this window.
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and home_step != HomeStep.NONE:
			if not cancel_home():
				return  # going through the hole: can't be picked up
			home_cancelled.emit()  # picked up on the way: trip's off
		if mb.pressed:
			state = State.DRAG
			_press_mouse = Vector2(DisplayServer.mouse_get_position())
			_grab = _anchor - _press_mouse
			_drag_moved = false
			_has_target = false
			drag_started.emit()
		elif state == State.DRAG:
			state = State.WANDER
			_rest_left = randf_range(_rest_min, _rest_max)
			_reset_trail()
			drag_ended.emit()
			if not _drag_moved:
				clicked.emit()
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		set_chase(not chase_on)
