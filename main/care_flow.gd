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
## Sleep (Phase 5): the toolbar's Sleep button or a click on the log sends the
## pet into the log to sleep (Zzz's float out of the hole). It wakes and crawls
## out at Energy 100, or on a log click / the Sleep button. Food, Sponge or Ball
## pressed while it's asleep only gets Zzz's from the log. On its way there
## (still walking), a click on it or a care item calls bedtime off.
## Tired (Energy <= [tired] energy): half speed, no chasing; after a short tired
## spell it goes to bed on its own. Woken while still tired, it stays up a while first.
## Mood (GameState.mood, Phase 5 step 3): chases only while playful (Fun >= 70).
## Sulking (Happiness <= 15): goes into the log (once no item is out) and pouts for
## about [mood] sulk_seconds while its meters fill up to Happiness 25, then comes
## out. Pressing Food or Ball cheers it up at once: it comes out for it. Sponge
## gets a broken heart from the hole. Care XP is blocked while sulking.
## Hiding (Phase 5 step 4): while awake and content or playful, every [hide]
## every_min-every_max seconds it pops into the log for stay_min-stay_max seconds.
## A log click or Food/Sponge/Ball brings it out early (the item works as usual);
## the Sleep button makes it fall asleep in there; tired in there = it dozes off;
## sulking in there = the hide becomes a sulk. Log click while sulking = broken heart.
## Needs: while awake, a meter at or below [emotes] low shows its emote bubble
## over the head now and then (low Energy shows a little Zzz instead).
## Sounds (Phase 7, main\sound.gd): munch per bite, bubbles while scrubbing, ball
## bounces, a chirp for rub hearts / meal eaten / clean / ball brought back.

const FOOD_TEX := preload("res://art/items/food.png")
const SPONGE_TEX := preload("res://art/items/sponge.png")
const BALL_TEX := preload("res://art/items/ball.png")
const HEART_TEX := preload("res://art/emotes/heart.png")
const BUBBLE_TEX := preload("res://art/fx/bubble.png")
const SPARKLE_TEX := preload("res://art/fx/sparkle.png")
const ZZZ_TEX := preload("res://art/fx/zzz.png")
## Meter -> its "I need this" emote bubble (Energy uses Zzz's instead).
const EMOTES := {
	"fullness": preload("res://art/emotes/food.png"),
	"cleanliness": preload("res://art/emotes/stink.png"),
	"fun": preload("res://art/emotes/question.png"),
	"affection": preload("res://art/emotes/heart_broken.png"),
}
const NEED_ORDER := ["fullness", "energy", "cleanliness", "fun", "affection"]
const MAX_FX := 16  # effect windows on screen at once

enum Feed { NONE, DRAG, GO, EAT }
enum Play { NONE, DRAG, FETCH, CARRY }
enum Sleep { AWAKE, GO, ASLEEP }
enum Sulk { NONE, GO, IN }  # sulking: not in the log / on its way in / inside
enum Hide { NONE, GO, IN }  # random hiding: not hiding / on its way in / inside

var state: GameState    # all set by main before add_child
var pet: Pet
var toolbar: CareToolbar
var home: Home
var tuning: ConfigFile
var item_scale := 1  # size of items and effects on screen (tuning [pet] item_scale)
var sound: Sound     # set by main (null in a bare CareFlow: no sounds)

var _eat_seconds := 2.5
var _food: ItemWindow
var _feed := Feed.NONE
var _eat_t := 0.0
var _munch_bites := 3  # munch sounds per meal (tuning [sound] munch_bites)
var _bites := 0        # munches played for this food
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
var _sleep := Sleep.AWAKE
var _zzz_every := 1.2
var _zzz_t := 0.0
var _wake_on_arrival := false  # woken while already crawling in: comes straight back out
var _swallow_click := false    # the click that picked it up off its bed trip doesn't open the meters
var _spell_min := 30.0
var _spell_max := 60.0
var _stay_up := 300.0
var _bed_t := -1.0     # tired spell: seconds until it goes to bed (< 0 = not counting)
var _stay_up_t := 0.0  # woken while tired: seconds it stays up before the tired spell starts
var _sulk := Sulk.NONE
var _hide := Hide.NONE
var _hide_every_min := 600.0
var _hide_every_max := 1200.0
var _hide_stay_min := 20.0
var _hide_stay_max := 60.0
var _hide_next := 600.0      # seconds (awake, out of the log) until the next hide
var _hide_left := 0.0        # seconds left inside while hiding
var _hide_out_on_arrival := false  # called out while already crawling in: comes straight back out
var _emote_low := 25.0
var _emote_every := 10.0
var _emote_seconds := 2.5
var _emote_t := 3.0  # first check a few seconds after start
var _emote_next := 0
var hold := false     # evolution screen up: no care, sleep, mood, hiding or need bubbles
var need_lift := 0.0  # need bubbles go this much higher (screen px) while the evolve icon is up


func _ready() -> void:
	_eat_seconds = float(tuning.get_value("care", "eat_seconds", _eat_seconds))
	_munch_bites = maxi(0, int(tuning.get_value("sound", "munch_bites", _munch_bites)))
	_scrub_px = float(tuning.get_value("care", "scrub_px", _scrub_px))
	_bubble_every = float(tuning.get_value("care", "bubble_every", _bubble_every))
	_fetch_speed = float(tuning.get_value("play", "fetch_speed", _fetch_speed))
	_zzz_every = float(tuning.get_value("sleep", "zzz_every", _zzz_every))
	_emote_low = float(tuning.get_value("emotes", "low", _emote_low))
	_emote_every = float(tuning.get_value("emotes", "every", _emote_every))
	_emote_seconds = float(tuning.get_value("emotes", "show_seconds", _emote_seconds))
	_spell_min = float(tuning.get_value("tired", "spell_min", _spell_min))
	_spell_max = maxf(_spell_min, float(tuning.get_value("tired", "spell_max", _spell_max)))
	_stay_up = float(tuning.get_value("tired", "stay_up", _stay_up))
	_hide_every_min = float(tuning.get_value("hide", "every_min", _hide_every_min))
	_hide_every_max = maxf(_hide_every_min, float(tuning.get_value("hide", "every_max", _hide_every_max)))
	_hide_stay_min = float(tuning.get_value("hide", "stay_min", _hide_stay_min))
	_hide_stay_max = maxf(_hide_stay_min, float(tuning.get_value("hide", "stay_max", _hide_stay_max)))
	_hide_next = randf_range(_hide_every_min, _hide_every_max)
	pet.rubbed.connect(_on_pet_rubbed)
	toolbar.item_pressed.connect(_on_item_pressed)
	toolbar.mouse_released.connect(_on_toolbar_released)
	pet.reached_goal.connect(_on_pet_reached)
	pet.drag_started.connect(_on_pet_drag_started)
	pet.drag_ended.connect(_on_pet_drag_ended)
	pet.entered_home.connect(_on_pet_entered_home)
	pet.home_cancelled.connect(_on_pet_home_cancelled)
	pet.left_home.connect(_on_pet_left_home)


func _process(delta: float) -> void:
	if hold:
		return
	if _feed == Feed.EAT:
		_eat_t += delta
		_food.set_eaten(clampf(_eat_t / _eat_seconds, 0.0, 1.0))
		if _bites < _munch_bites and _eat_t >= _eat_seconds * _bites / _munch_bites:
			_bites += 1
			_sfx("munch")
		if _eat_t >= _eat_seconds:
			pet.set_busy(false, "eat")
			pet.play_head("happy")
			_sfx("chirp")
			state.do_care("feed")
			_end_feed("eaten")
	if _sponge != null and _sponge.dragging:
		_scrub_step()
	match _play:
		Play.FETCH:
			pet.go_to(_approach(_ball.center()), _fetch_speed)  # follows the ball as it rolls
		Play.CARRY:
			_ball.set_center(pet.mouth_position())
	if _sleep == Sleep.ASLEEP:
		_sleep_step(delta)
	_mood_step(delta)
	_emote_t -= delta
	if _emote_t <= 0.0:
		_emote_t = _emote_every
		if _sleep == Sleep.AWAKE and pet.visible and not pet.in_home():
			_show_need()


func _on_item_pressed(item: String) -> void:
	if item == "sleep":
		toggle_sleep()
		return
	if _sleep == Sleep.GO and pet.cancel_home():
		_awake("woken up for the %s" % item)  # still walking to bed: stays out for it
	var was_hiding := _hide != Hide.NONE
	if was_hiding:
		_stop_hiding("came out for the %s" % item)  # the item works as usual
	if pet.in_home() and not was_hiding:
		if _sulk == Sulk.IN and _sleep == Sleep.AWAKE and (item == "food" or item == "ball"):
			_lure_out(item)  # a treat: sulk's over, out it comes (the item works as usual)
		elif _sleep != Sleep.AWAKE or _sulk != Sulk.NONE:
			if _sleep != Sleep.AWAKE:
				_zzz_from_hole()  # asleep (or crawling in to sleep): Zzz's answer from the log
			elif _sulk == Sulk.IN:
				_from_hole(EMOTES["affection"])  # sulking: a broken heart from the log
			print("Care: %s ignored (pet is in the log)" % item)
			return
		# else it's on its way out of the log: the item works as usual
	match item:
		"food":
			_start_feed()
		"sponge":
			_start_clean()
		"ball":
			_start_play()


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
	it.scale_px = item_scale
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
	_bites = 0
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
	# clicked (if it was a click) comes right after this; forget the swallowed click after that.
	_clear_swallow_click.call_deferred()


func _clear_swallow_click() -> void:
	_swallow_click = false


func _end_feed(why: String) -> void:
	if _food != null:
		_food.queue_free()
		_food = null
	if _feed == Feed.EAT:
		pet.set_busy(false, "eat")  # put away mid-meal (e.g. bedtime): don't leave it standing frozen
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
	_sfx("chirp")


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
		_sfx("bubble")
		_fx(BUBBLE_TEX, c + Vector2(randf_range(-10, 10), randf_range(-6, 6)), 30.0, 0.9,
			randf_range(-8, 8))
	if _scrub >= _scrub_px:
		state.do_care("clean")
		pet.play_head("happy")
		_sfx("chirp")
		for i in 5:
			_fx(BUBBLE_TEX, c + Vector2(randf_range(-20, 20), randf_range(-8, 8)), 40.0, 1.1,
				randf_range(-12, 12))
		_fx(SPARKLE_TEX, pet.over_head(14), 20.0, 0.8)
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
	_ball.bounced.connect(_sfx.bind("bounce"))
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
		_sfx("chirp")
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


# ---------------------------------------------------------------- sleep

## Sleep button: off to bed, or wake up if going/asleep. Hiding: it sleeps in there.
func toggle_sleep() -> void:
	if _sleep != Sleep.AWAKE:
		wake("woken up")
	elif _hide == Hide.IN and pet.is_inside():
		_hide = Hide.NONE
		_next_hide()
		_fall_asleep("Sleep pressed while hiding")
	elif _hide == Hide.GO:
		_hide = Hide.NONE  # on its way in to hide: it's a bed trip now
		_hide_out_on_arrival = false
		_next_hide()
		_go_to_bed("hiding trip is now a bed trip")  # (enter_home does nothing: already on its way)
	elif pet.in_home():
		print("Sleep: ignored (pet is in the log)")
	else:
		_go_to_bed("off to bed")


## Click on the log: wakes it (asleep), brings it out (hiding), a broken heart
## from the hole (sulking), otherwise off to bed.
func on_log_clicked() -> void:
	if _sleep != Sleep.AWAKE:
		wake("woken up")
	elif _hide != Hide.NONE:
		_stop_hiding("log clicked")
	elif _sulk == Sulk.IN:
		_from_hole(EMOTES["affection"])
		print("Mood: log clicked while sulking (broken heart)")
	elif pet.in_home():
		print("Log click ignored (pet is in/at the log)")
	else:
		_go_to_bed("off to bed")


## A quick click on the pet: wakes it if it's on its way to bed (and swallows
## the click that picked it up off its bed trip). Returns true if the click was
## used (so it doesn't also open the meters panel).
func try_wake() -> bool:
	if _swallow_click:
		_swallow_click = false
		return true
	if _sleep == Sleep.AWAKE:
		return false
	wake("woken up")
	return true


func is_sleeping() -> bool:
	return _sleep != Sleep.AWAKE


func is_sulking() -> bool:
	return _sulk != Sulk.NONE


## Wakes it: still walking to the log = bedtime's off; already crawling in =
## comes straight back out once inside; asleep = crawls out of the log.
func wake(why: String) -> void:
	match _sleep:
		Sleep.AWAKE:
			return
		Sleep.GO:
			if not pet.cancel_home():
				_wake_on_arrival = true
				toolbar.set_active("sleep", false)
				print("Sleep: %s (already crawling in; coming straight back out)" % why)
				return
		Sleep.ASLEEP:
			state.asleep = false
			if _sulk == Sulk.NONE:
				_come_out()  # (sulking: stays in the log, awake)
	_awake(why)


## Awake again. Still tired? It stays up for [tired] stay_up before the next tired spell.
func _awake(why: String) -> void:
	_sleep = Sleep.AWAKE
	_wake_on_arrival = false
	toolbar.set_active("sleep", false)
	_bed_t = -1.0
	_stay_up_t = _stay_up if state.mood.is_tired(state.meters) else 0.0
	print("Sleep: %s (Energy %.0f)" % [why, _energy()])


## Puts back anything out on the desktop (food, ball, sponge).
func put_away_items(why: String) -> void:
	if _food != null:
		_end_feed(why)
	if _ball != null:
		_end_play(why)
	if _sponge != null:
		_end_clean(why)


func _go_to_bed(why: String) -> void:
	put_away_items("put away for bedtime")  # anything out on the desktop goes back first
	_sleep = Sleep.GO
	_wake_on_arrival = false
	toolbar.set_active("sleep", true)
	pet.set_tired(false)  # the log trip has its own speeds
	pet.enter_home(home.door_position())
	print("Sleep: ", why)


func _on_pet_entered_home() -> void:
	if _sulk == Sulk.GO:
		if state.mood.sulking:
			_sulk = Sulk.IN
			state.mood.start_recovery(state.meters)
			print("Mood: sulking in the log")
		else:
			_sulk = Sulk.NONE  # cheered up while crawling in: straight back out
			_come_out.call_deferred()  # after main has shown the eyes in the hole
		return
	if _hide == Hide.GO:
		if _hide_out_on_arrival:
			_hide = Hide.NONE
			_hide_out_on_arrival = false
			_come_out.call_deferred()  # after main has shown the eyes in the hole
			print("Hide: called out on the way in")
		else:
			_hide = Hide.IN
			_hide_left = randf_range(_hide_stay_min, _hide_stay_max)
			print("Hide: hiding in the log for %.0f s" % _hide_left)
		return
	if _sleep != Sleep.GO:
		return  # crawled in some other way (nothing to do)
	if _wake_on_arrival:
		_awake("woken on the way in")
		_come_out.call_deferred()  # after main has shown the eyes in the hole
		return
	_fall_asleep("zzz in the log")


## Already inside the log: goes to sleep right there.
func _fall_asleep(why: String) -> void:
	_sleep = Sleep.ASLEEP
	_wake_on_arrival = false
	toolbar.set_active("sleep", true)
	state.asleep = true
	_zzz_t = 0.5
	print("Sleep: %s (Energy %.0f)" % [why, _energy()])


## Out of the log: if food went down while it was crawling out, go get it.
func _on_pet_left_home() -> void:
	if _feed == Feed.GO:
		_send_pet_to_food()


## Picked up while walking to bed (or to sulk): that trip's off. (Still
## sulking? It sets off again once it's let go.)
func _on_pet_home_cancelled() -> void:
	if _sulk == Sulk.GO:
		_sulk = Sulk.NONE
		_swallow_click = true
		print("Mood: picked up on the way to sulk")
	elif _hide == Hide.GO:
		_hide = Hide.NONE
		_swallow_click = true
		_next_hide()
		print("Hide: picked up on the way to hide")
	elif _sleep == Sleep.GO:
		_swallow_click = true  # the click that picked it up doesn't also open the meters
		_awake("picked up on the way to bed")


func _come_out() -> void:
	home.set_occupied(false)
	pet.leave_home(home.door_position())


func _sleep_step(delta: float) -> void:
	if _energy() >= 100.0:
		wake("fully rested")
		return
	_zzz_t -= delta
	if _zzz_t <= 0.0:
		_zzz_t = _zzz_every
		_zzz_from_hole()


## A Zzz floats up and away from the hole in the log.
func _zzz_from_hole() -> void:
	_from_hole(ZZZ_TEX)


func _from_hole(tex: Texture2D) -> void:
	if home.visible:
		_fx(tex, home.door_position() + Vector2(-4, -6), 30.0, 1.8, randf_range(-14, -4))


## Tired (Energy at or below [tired] energy): slower and no chasing; after a tired
## spell of [tired] spell_min-spell_max seconds it goes to bed on its own (not
## while an item is out or it's being held).
func _tired_step(delta: float) -> void:
	var tired := state.mood.is_tired(state.meters) and not pet.in_home()
	pet.set_tired(tired)
	if not tired:
		_bed_t = -1.0
		if not state.mood.is_tired(state.meters):
			_stay_up_t = 0.0
		return
	if _stay_up_t > 0.0:
		_stay_up_t -= delta
		return
	if _bed_t < 0.0:
		_bed_t = randf_range(_spell_min, _spell_max)
		print("Sleep: tired; bed in %.0f s" % _bed_t)
	_bed_t -= delta
	if _bed_t <= 0.0 and _food == null and _ball == null and _sponge == null \
			and pet.state != Pet.State.DRAG:
		_go_to_bed("tired, off to bed on its own")


func _energy() -> float:
	return state.meters.get_meter("energy")


# ---------------------------------------------------------------- mood (behavior picker)

## Every frame: playful decides chasing; sulking sends it into the log and keeps
## it there; otherwise the tired rules run.
func _mood_step(delta: float) -> void:
	pet.set_playful(state.mood.is_playful(state.meters))
	if state.mood.sulking:
		if _hide != Hide.NONE:
			_hide = Hide.NONE  # the hide turns into a sulk (it stays in / keeps going in)
			_hide_out_on_arrival = false
			_next_hide()
			print("Hide: sulking now")
		_sulk_step(delta)
	elif _sulk != Sulk.NONE:
		_stop_sulking()
	if _sleep == Sleep.AWAKE and _sulk == Sulk.NONE:
		_hide_step(delta)
		_tired_step(delta)


func _sulk_step(delta: float) -> void:
	match _sulk:
		Sulk.NONE:
			if pet.is_inside():
				_sulk = Sulk.IN  # already in the log (asleep, or a dev trip): stays in
				state.mood.start_recovery(state.meters)
				print("Mood: sulking in the log")
			elif not pet.in_home() and _food == null and _ball == null and _sponge == null \
					and pet.state != Pet.State.DRAG:
				_sulk = Sulk.GO
				pet.set_tired(false)  # the log trip has its own speeds
				pet.enter_home(home.door_position())
				print("Mood: sulking, off to the log (Happiness %.1f)" % state.meters.happiness())
		Sulk.IN:
			state.mood.recover(state.meters, delta)  # pouts while its meters fill up


## Food or Ball pressed while it sulks in the log: cheered up, it crawls out.
func _lure_out(item: String) -> void:
	state.cheer_up()
	_sulk = Sulk.NONE
	_come_out()
	print("Mood: lured out by the %s" % item)


## Happiness back up to [mood] sulk_end: comes out (asleep: stays asleep and
## comes out when it wakes).
func _stop_sulking() -> void:
	match _sulk:
		Sulk.GO:
			if pet.cancel_home():
				_sulk = Sulk.NONE
			# else it's crawling in: _on_pet_entered_home sends it straight back out
		Sulk.IN:
			_sulk = Sulk.NONE
			if _sleep == Sleep.AWAKE and pet.is_inside():
				_come_out()
	if _sulk == Sulk.NONE:
		print("Mood: cheered up (Happiness %.1f)" % state.meters.happiness())


# ---------------------------------------------------------------- random hiding

## Awake and not sulking: counts down to the next hide while it's out; while
## hiding, counts down its time in the log (tired in there = it dozes off).
func _hide_step(delta: float) -> void:
	match _hide:
		Hide.NONE:
			if pet.in_home():
				return  # on its way out of the log (the clock runs only while it's out)
			_hide_next -= delta
			if _hide_next > 0.0:
				return
			_next_hide()
			if _can_hide():
				_start_hide("time to hide")
			else:
				print("Hide: skipped (busy or not in the mood); next in %.0f s" % _hide_next)
		Hide.IN:
			if state.mood.is_tired(state.meters):
				_hide = Hide.NONE
				_fall_asleep("tired, dozed off while hiding")
				return
			_hide_left -= delta
			if _hide_left <= 0.0:
				_stop_hiding("done hiding")


func _can_hide() -> bool:
	return pet.visible and not pet.in_home() and state.mood.can_hide(state.meters) \
		and _food == null and _ball == null and _sponge == null \
		and pet.state != Pet.State.DRAG


func _next_hide() -> void:
	_hide_next = randf_range(_hide_every_min, _hide_every_max)


func _start_hide(why: String) -> void:
	_hide = Hide.GO
	_hide_out_on_arrival = false
	pet.set_tired(false)  # the log trip has its own speeds
	pet.enter_home(home.door_position())
	print("Hide: ", why)


## Hiding's over (time's up, log click, an item pressed): out it comes. Still
## walking there = the trip's off; already crawling in = straight back out.
func _stop_hiding(why: String) -> void:
	match _hide:
		Hide.GO:
			if pet.cancel_home():
				_hide = Hide.NONE
			else:
				_hide_out_on_arrival = true  # _on_pet_entered_home sends it back out
		Hide.IN:
			_hide = Hide.NONE
			if pet.is_inside():
				_come_out()
	_next_hide()
	print("Hide: ", why)


## Dev tray item: hide now, or come out if hiding.
func dev_hide() -> void:
	if _sleep != Sleep.AWAKE or _sulk != Sulk.NONE:
		print("Hide (dev): ignored while it's asleep, going to bed or sulking")
	elif _hide != Hide.NONE:
		_stop_hiding("dev: come out")
	elif pet.in_home():
		print("Hide (dev): ignored (it's on its way out of the log)")
	else:
		_start_hide("dev: hide now")


# ---------------------------------------------------------------- needs (emote bubbles)

## Shows one low meter's emote over the head, taking turns when several are low.
func _show_need() -> void:
	var low: Array[String] = []
	for n in NEED_ORDER:
		if state.meters.get_meter(n) <= _emote_low:
			low.append(n)
	if low.is_empty():
		return
	var need := low[_emote_next % low.size()]
	_emote_next += 1
	var above := func() -> Vector2: return pet.over_head(36 + need_lift)
	var at: Vector2 = above.call()
	if need == "energy":
		_fx(ZZZ_TEX, at, 16.0, 1.6, 6.0)  # tired: a little yawn of Zzz's
	else:
		_fx(EMOTES[need], at, 4.0, _emote_seconds, 0.0, above, 0.8)


# ---------------------------------------------------------------- effects

## Starts a sound effect (main\sound.gd decides if it's heard); never waits.
func _sfx(sound_name: String) -> void:
	if sound != null:
		sound.play(sound_name)


## A few hearts float up from the pet's head.
func _hearts() -> void:
	var h := pet.head_position()
	for i in 3:
		_fx(HEART_TEX, h + Vector2(randf_range(-14, 14), -16 - i * 6), 36.0, 1.2,
			randf_range(-10, 10))


## For other flows (growing): same as _fx.
func fx(tex: Texture2D, at: Vector2, rise: float, life: float,
		drift := 0.0, follow := Callable(), fade_from := 0.6) -> void:
	_fx(tex, at, rise, life, drift, follow, fade_from)


## Starts a floating effect window at a screen point (skipped if too many are up).
## follow (optional) makes it track a moving point instead of staying at `at`.
func _fx(tex: Texture2D, at: Vector2, rise: float, life: float,
		drift := 0.0, follow := Callable(), fade_from := 0.6) -> void:
	if _fx_count >= MAX_FX:
		return
	var f := FxWindow.new()
	f.texture = tex
	f.scale_px = item_scale
	f.start = at
	f.rise = rise
	f.life = life
	f.drift = drift
	f.follow = follow
	f.fade_from = fade_from
	f.tree_exited.connect(func() -> void: _fx_count -= 1)
	_fx_count += 1
	add_child(f)
