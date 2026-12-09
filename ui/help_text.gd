class_name HelpText
extends RefCounted
## The owner guide (design §7, §9 Round 8 P9): the 5 Help pages and the first-start
## hello banner. Plain data, so the Help window draws it and GUT tests can read it.
## The README's "Looking after it" section says the same things: change both together.
## Numbers that live in tuning.cfg (hotkey, free days away, low meter) come in through
## `info`, so Help never disagrees with the tuning file.

const PAGES := ["Meters", "Care", "Home & moods", "Growing", "Tray & tips"]

const FOOD := "res://art/emotes/food.png"
const ZZZ := "res://art/fx/zzz.png"
const STINK := "res://art/emotes/stink.png"
const QUESTION := "res://art/emotes/question.png"
const BROKEN := "res://art/emotes/heart_broken.png"
const HEART := "res://art/emotes/heart.png"
const POP := "res://art/fx/pop.png"
const EVOLVE := "res://art/emotes/evolve.png"
const SPARKLE := "res://art/fx/sparkle.png"
const ICON_FOOD := "res://art/ui/icon_food.png"
const ICON_SPONGE := "res://art/ui/icon_sponge.png"
const ICON_BALL := "res://art/ui/icon_ball.png"
const ICON_SLEEP := "res://art/ui/icon_sleep.png"


## The hello banner on first start: [bright part, dimmer part].
static func hello(pet_name: String) -> Array:
	return ["Hi! I'm %s." % pet_name, "Right-click my tray icon for Help."]


## All 5 pages: [{"title": String, "lines": [[icon path or "", text], ...]}, ...].
## info: "name" (pet name), "hotkey" ("" = no hotkey right now), "grace_days", "low".
static func pages(info: Dictionary) -> Array:
	var n := str(info.get("name", "Duizendpoot"))
	var hotkey := str(info.get("hotkey", ""))
	var grace := int(info.get("grace_days", 3))
	var low := int(info.get("low", 25))
	var hide_line := ("Press %s anywhere to hide or show %s, the log and the toolbar at once, "
		+ "e.g. before you share your screen.") % [hotkey, n]
	if hotkey == "":
		hide_line = "The hide hotkey isn't working right now (another app may own it). " \
			+ "Use the tray icon instead."
	return [
		{"title": PAGES[0], "lines": [
			["", "%s has five meters. 100 is good. Click %s (or tray Meters) to see them." % [n, n]],
			[FOOD, "Fullness: feed it."],
			[ZZZ, "Energy: let it sleep. Food helps a little too."],
			[STINK, "Clean: give it a bath with the sponge."],
			[QUESTION, "Fun: throw the ball, or pet it."],
			[BROKEN, "Affection: pet it, feed it and play with it."],
			[HEART, "Happiness is the average of the other five."],
			["", "When a meter drops to %d or below, its bubble (pictures above) pops up over %s's head." % [low, n]],
			["", "Meters keep dropping slowly while the app is closed, but never below 10."],
		]},
		{"title": PAGES[1], "lines": [
			["", "The care toolbar sits right of the log, in the bottom-right corner. Click the little arrow tab on its left to fold it away or open it."],
			[ICON_FOOD, "Food: drag it onto the desktop and let go. %s walks over and eats it." % n],
			[HEART, "Pet: rub the mouse back and forth over %s (no button)." % n],
			[ICON_SPONGE, "Sponge: drag it over %s and scrub until it sparkles." % n],
			[ICON_BALL, "Ball: drag it out and let go while moving to throw it. %s fetches it." % n],
			[ICON_SLEEP, "Sleep: press it or click the log. %s sleeps in the log until it's full of energy. Click to wake it early." % n],
			["", "A greyed-out item is resting; the number is the seconds left. Drop an item on the toolbar or log to put it back."],
		]},
		{"title": PAGES[2], "lines": [
			["", "The log is %s's home. It sleeps, sulks and hides in there." % n],
			[HEART, "Playful (lots of Fun): it chases your mouse. Right-click %s or use tray Chase mouse to turn chasing off." % n],
			[ZZZ, "Tired: it slows down, then goes to bed by itself."],
			[BROKEN, "Sulking (very unhappy): it pouts in the log for a couple of minutes, then comes out. Food or Ball cheers it up at once. No XP while it sulks."],
			[QUESTION, "Now and then it hides in the log for a bit. Click the log, or press Food, Sponge or Ball, to bring it out."],
			["", "Clicking the log while it's inside wakes it up or brings it out."],
		]},
		{"title": PAGES[3], "lines": [
			[POP, "Care earns XP (up to a daily limit), and a happy %s earns a little on its own. Enough XP grows a new body segment." % n],
			[EVOLVE, "After 10 new segments it's ready to evolve: this arrow bobs over its head. Click %s when you want to watch." % n],
			[SPARKLE, "It goes from form 0 to 1 to 2. Form 2 is the last one: fully grown at 15 segments."],
			[BROKEN, "Away more than %d days? It loses a segment for each extra day and can go back a form. A weekend away is always safe." % grace],
			["", "The meters panel shows its form, segments and XP."],
		]},
		{"title": PAGES[4], "lines": [
			["", "Right-click the tray icon (by the clock) for the menu. Left-click it to hide or show %s." % n],
			["", hide_line],
			["", "%s hides by itself while a game or video is full-screen, and comes back after." % n],
			["", "Drag %s to move it. Tray Pet size makes it 2× or 3×. Rename gives it a new name." % n],
			["", "Sound starts off; turn it on in the tray. Start with Windows starts %s when you log in." % n],
			["", "%s keeps living while hidden. It's saved every minute and when you quit." % n],
		]},
	]
