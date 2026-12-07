class_name CareFlow
extends Node
## Runs the care interactions between the toolbar, items out on the desktop and
## the pet (design §5.2, plan Phase 4). Meters and XP change through
## GameState.do_care() when an interaction finishes.
## Feed: drag food out of the toolbar and drop it; the pet walks over and eats
## it bite by bite. Dropping it back on the toolbar or home puts it away.

const FOOD_TEX := preload("res://art/items/food.png")

enum Feed { NONE, DRAG, GO, EAT }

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


func _ready() -> void:
	_eat_seconds = float(tuning.get_value("care", "eat_seconds", _eat_seconds))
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
			pet.set_busy(false)
			pet.play_head("happy")
			state.do_care("feed")
			_end_feed("eaten")


func _on_item_pressed(item: String) -> void:
	match item:
		"food":
			_start_feed()
		_:
			print("Toolbar: %s comes in a later step" % item)


## The toolbar keeps the mouse while its button is held (Windows), so a release
## after dragging an item out may arrive there instead of at the item.
func _on_toolbar_released() -> void:
	if _food != null and _food.dragging:
		_food.drop()


## True if a screen point is over the toolbar or the home (drop there = put back).
func _over_ui(p: Vector2) -> bool:
	return Rect2(toolbar.position, toolbar.size).has_point(p) \
		or Rect2(home.screen_rect()).has_point(p)


func _make_item(tex: Texture2D) -> ItemWindow:
	var it := ItemWindow.new()
	it.texture = tex
	it.scale_px = scale_px
	add_child(it)
	return it


# ---------------------------------------------------------------- feed

func _start_feed() -> void:
	if _food != null:
		return
	_food = _make_item(FOOD_TEX)
	_food.dropped.connect(_on_food_dropped)
	_food.grabbed.connect(_on_food_grabbed)
	toolbar.set_busy("food", true)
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
		pet.set_busy(false)
	pet.cancel_goal()
	_feed = Feed.DRAG


## Head goes beside the food (on the side it's coming from), so it walks in facing it.
func _send_pet_to_food() -> void:
	var c := _food.center()
	var side := 1.0 if pet.head_position().x >= c.x else -1.0
	pet.go_to(c + Vector2(side * pet.mouth_reach(), 0))


func _on_pet_reached() -> void:
	if _feed != Feed.GO:
		return
	_feed = Feed.EAT
	pet.set_busy(true)
	pet.play_head("eat")


## Picked up mid-meal: it goes back to the food once it's let go.
func _on_pet_drag_started() -> void:
	if _feed == Feed.EAT:
		pet.set_busy(false)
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
	print("Feed: ", why)
