class_name CareFlow
extends Node
## Runs the care interactions between the toolbar, items out on the desktop and
## the pet (design §5.2, plan Phase 4). Meters and XP change through
## GameState.do_care() when an interaction finishes.
## Feed: drag food out of the toolbar and drop it; the pet walks over and eats
## it bite by bite. Dropping it back on the toolbar or home puts it away.
## Pet: rub the mouse back and forth over the pet (hearts).
## Clean: drag the sponge out and scrub the pet (bubbles); letting go puts it away.
## Play: drag the ball out and fling it (let go while moving); it flies, bounces
## and rolls to a stop. The pet chases it, picks it up and carries it back to
## the toolbar. Food and ball are never out together (both send the pet somewhere).

const FOOD_TEX := preload("res://art/items/food.png")
const SPONGE_TEX := preload("res://art/items/sponge.png")
const BALL_TEX := preload("res://art/items/ball.png")
const HEART_TEX := preload("res://art/emotes/heart.png")
const BUBBLE_TEX := preload("res://art/fx/bubble.png")
const SPARKLE_TEX := preload("res://art/fx/sparkle.png")
const MAX_FX := 16  # effect windows on screen at once

enum Feed { NONE, DRAG, GO, EAT }
enum Play { NONE, DRAG, FETCH, CARRY }

var state: GameState    # all set by main before add_child
var pet: Pet
var toolbar: CareToolbar
var home: Home
var tuning: ConfigFile
var scale_px := 2

var _eat_seconds := 2.5
var _food: ItemWindow
var _feed := Feed.NONE
var _eat_t := 0.0
var _scrub_px := 600.0
var _bubble_every := 40.0
var _sponge: ItemWindow
var _scrub := 0.0
var _bubble_acc := 0.0
var _scrubbing := false
var _sponge_last := Vector2.ZERO
var _fx_count := 0
var _ball: ItemWindow
var _play := Play.NONE
var _fetch_speed := 140.0


func _ready() -> void:
	_eat_seconds = float(tuning.get_value("care", "eat_seconds", _eat_seconds))
	_scrub_px = float(tuning.get_value("care", "scrub_px", _scrub_px))
	_bubble_every = float(tuning.get_value("care", "bubble_every", _bubble_every))
	_fetch_speed = float(tuning.get_value("play", "fetch_speed", _fetch_speed))
	pet.rubbed.connect(_on_pet_rubbed)
	toolbar.item_pressed.connect(_on_item_pressed)
	toolbar.mouse_released.connect(_on_toolbar_released)
	pet.reached_goal.connect(_on_pet_reached)
	pet.drag_started.connect(_on_pet_drag_started)
	pet.drag_ended.connect(_on_pet_drag_ended)


func _process(delta: float) -> void:
	if _feed == Feed.EAT:
		_eat_t += delta
		_food.set_eaten(clampf(_eat_t / _eat_seconds, 0.0, 1.0))
		if _eat_t >= _eat_seconds:
			pet.set_busy(false, "eat")
			pet.play_head("happy")
			state.do_care("feed")
			_end_feed("eaten")
	if _sponge != null and _sponge.dragging:
		_scrub_step()
	match _play:
		Play.FETCH:
			pet.go_to(_approach(_ball.center()), _fetch_speed)  # follows the ball as it rolls
		Play.CARRY:
			_ball.set_center(pet.mouth_position())


func _on_item_pressed(item: String) -> void:
	match item:
		"food":
			_start_feed()
		"sponge":
			_start_clean()
		"ball":
			_start_play()
		_:
			print("Toolbar: %s comes in a later step" % item)


## The toolbar keeps the mouse while its button is held (Windows), so a release
## after dragging an item out may arrive there instead of at the item.
func _on_toolbar_released() -> void:
	if _food != null and _food.dragging:
		_food.drop()
	if _sponge != null and _sponge.dragging:
		_sponge.drop()
	if _ball != null and _ball.dragging:
		_ball.drop()


## True if a screen point is over the toolbar or the home (drop there = put back).
func _over_ui(p: Vector2) -> bool:
	return Rect2(toolbar.position, toolbar.size).has_point(p) \
		or Rect2(home.screen_rect()).has_point(p)


func _make_item(tex: Texture2D, throwable := false) -> ItemWindow:
	var it := ItemWindow.new()
	it.texture = tex
	it.scale_px = scale_px
	if throwable:
		it.throwable = true
		it.area = Rect2(pet.roam_area())
		for key in ["fling_min", "max_speed", "friction", "air_drag", "wall_bounce",
				"hop_px", "hop_factor", "gravity"]:
			if tuning.has_section_key("play", key):
				it.set(key, float(tuning.get_value("play", key)))
	add_child(it)
	return it


## Where the head centre goes to reach a point with its mouth: beside it, on
## the side the pet is coming from, so it walks in facing it.
func _approach(p: Vector2) -> Vector2:
	var side := 1.0 if pet.head_position().x >= p.x else -1.0
	return p + Vector2(side * pet.mouth_reach(), 0)


# ---------------------------------------------------------------- feed

func _start_feed() -> void:
	if _food != null or _ball != null:
		return
	_food = _make_item(FOOD_TEX)
	_food.dropped.connect(_on_food_dropped)
	_food.grabbed.connect(_on_food_grabbed)
	toolbar.set_busy("food", true)
	toolbar.set_busy("ball", true)
	_feed = Feed.DRAG
	_eat_t = 0.0  # each new food starts whole (a meal interrupted by a drag keeps its progress)
	_food.begin_drag()


func _on_food_dropped(c: Vector2) -> void:
	if _over_ui(c):
		_end_feed("put back")
		return
	var area := Rect2(pet.roam_area())
	var half := Vector2(_food.size) / 2.0
	_food.set_center(c.clamp(area.position + half, area.end - half))
	_feed = Feed.GO
	_send_pet_to_food()
	print("Feed: food dropped, pet on its way")


func _on_food_grabbed() -> void:
	if _feed == Feed.EAT:
		pet.set_busy(false, "eat")
	pet.cancel_goal()
	_feed = Feed.DRAG


func _send_pet_to_food() -> void:
	pet.go_to(_approach(_food.center()))


func _on_pet_reached() -> void:
	if _feed == Feed.GO:
		_feed = Feed.EAT
		pet.set_busy(true, "eat")
		pet.play_head("eat")
	elif _play == Play.FETCH:
		_pick_up_ball()
	elif _play == Play.CARRY:
		_ball_home()


## Picked up mid-meal: it goes back to the food once it's let go.
func _on_pet_drag_started() -> void:
	if _feed == Feed.EAT:
		pet.set_busy(false, "eat")
		_feed = Feed.GO


func _on_pet_drag_ended() -> void:
	if _feed == Feed.GO:
		_send_pet_to_food()


func _end_feed(why: String) -> void:
	if _food != null:
		_food.queue_free()
		_food = null
	if _feed == Feed.GO or _feed == Feed.EAT:
		pet.cancel_goal()
	_feed = Feed.NONE
	toolbar.set_busy("food", false)
	toolbar.set_busy("ball", false)
	print("Feed: ", why)


# ---------------------------------------------------------------- pet (rub)

func _on_pet_rubbed() -> void:
	if not state.do_care("pet"):
		print("Pet: on cooldown (%.0f s left)" % state.care.cooldown_left("pet", state.care_now()))
		return
	pet.play_head("happy")
	_hearts()


# ---------------------------------------------------------------- clean

func _start_clean() -> void:
	if _sponge != null:
		return
	_sponge = _make_item(SPONGE_TEX)
	_sponge.pickable = false
	_sponge.dropped.connect(func(_c: Vector2) -> void: _end_clean("sponge put away"))
	toolbar.set_busy("sponge", true)
	_scrub = 0.0
	_bubble_acc = 0.0
	_scrubbing = false
	_sponge.begin_drag()
	_sponge_last = _sponge.center()


## While the sponge is held: scrubbing over the pet adds up; bubbles as it goes.
func _scrub_step() -> void:
	var c := _sponge.center()
	var moved := c.distance_to(_sponge_last)
	_sponge_last = c
	var over := pet.is_over(c)
	if over and not _scrubbing:
		_scrubbing = true
		pet.set_busy(true, "bath")
		pet.play_head("bath")
	elif not over and _scrubbing:
		_scrubbing = false
		pet.set_busy(false, "bath")
	if not over:
		return
	_scrub += moved
	_bubble_acc += moved
	if _bubble_acc >= _bubble_every:
		_bubble_acc = 0.0
		_fx(BUBBLE_TEX, 2, c + Vector2(randf_range(-10, 10), randf_range(-6, 6)), 30.0, 0.9,
			randf_range(-8, 8))
	if _scrub >= _scrub_px:
		state.do_care("clean")
		pet.play_head("happy")
		for i in 5:
			_fx(BUBBLE_TEX, 2, c + Vector2(randf_range(-20, 20), randf_range(-8, 8)), 40.0, 1.1,
				randf_range(-12, 12))
		_fx(SPARKLE_TEX, 4, pet.head_position() + Vector2(0, -14), 20.0, 0.8)
		_end_clean("clean!")


func _end_clean(why: String) -> void:
	if _scrubbing:
		pet.set_busy(false, "bath")
	_scrubbing = false
	if _sponge != null:
		_sponge.queue_free()
		_sponge = null
	toolbar.set_busy("sponge", false)
	print("Clean: ", why)


# ---------------------------------------------------------------- play

func _start_play() -> void:
	if _ball != null or _food != null:
		return
	_ball = _make_item(BALL_TEX, true)
	_ball.dropped.connect(_on_ball_dropped)
	_ball.grabbed.connect(_on_ball_grabbed)
	toolbar.set_busy("ball", true)
	toolbar.set_busy("food", true)
	_play = Play.DRAG
	_ball.begin_drag()


func _on_ball_dropped(c: Vector2) -> void:
	if _over_ui(c):
		_end_play("ball put back")
		return
	_play = Play.FETCH
	print("Play: ball %s, pet chasing it" % ("thrown" if _ball.is_moving() else "dropped"))


## Picked up again (even out of the pet's mouth): the pet stops and waits for the next throw.
func _on_ball_grabbed() -> void:
	if _play == Play.FETCH or _play == Play.CARRY:
		pet.cancel_goal()
	_play = Play.DRAG


## Caught it (rolling or not): carry it back to the ball's slot on the toolbar.
func _pick_up_ball() -> void:
	_ball.stop()
	_play = Play.CARRY
	pet.play_head("happy")
	pet.go_to(_approach(toolbar.slot_center("ball")), _fetch_speed)
	print("Play: got the ball, bringing it back")


func _ball_home() -> void:
	if state.do_care("play"):
		pet.play_head("happy")
		_hearts()
	_end_play("fetched!")


func _end_play(why: String) -> void:
	if _play == Play.FETCH or _play == Play.CARRY:
		pet.cancel_goal()
	_play = Play.NONE
	if _ball != null:
		_ball.queue_free()
		_ball = null
	toolbar.set_busy("ball", false)
	toolbar.set_busy("food", false)
	print("Play: ", why)


# ---------------------------------------------------------------- effects

## A few hearts float up from the pet's head.
func _hearts() -> void:
	var h := pet.head_position()
	for i in 3:
		_fx(HEART_TEX, 1, h + Vector2(randf_range(-14, 14), -16 - i * 6), 36.0, 1.2,
			randf_range(-10, 10))


## Starts a floating effect window at a screen point (skipped if too many are up).
func _fx(tex: Texture2D, frames: int, at: Vector2, rise: float, life: float,
		drift := 0.0) -> void:
	if _fx_count >= MAX_FX:
		return
	var f := FxWindow.new()
	f.texture = tex
	f.frames = frames
	f.scale_px = scale_px
	f.start = at
	f.rise = rise
	f.life = life
	f.drift = drift
	f.tree_exited.connect(func() -> void: _fx_count -= 1)
	_fx_count += 1
	add_child(f)
