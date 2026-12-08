class_name Mood
extends RefCounted
## The pet's mood from its meters (design §5.3, plan Phase 5 step 3).
## Pure logic with no nodes, so it's unit tested (test/test_mood.gd);
## main/care_flow.gd acts on it. It's a desk toy: nothing here should leave
## the owner waiting.
## SULKING - starts at Happiness <= sulk_start, ends at >= sulk_end. It pouts in
##           the log for about sulk_seconds while its meters fill up evenly to
##           Happiness sulk_end, then comes out. Food or the ball cheers it up
##           at once (meters filled to sulk_end). No care XP while sulking.
## TIRED   - Energy <= tired_energy.
## PLAYFUL - Fun >= playful_fun (chases the mouse, if chasing is switched on).
## CONTENT - anything else.

enum Kind { CONTENT, PLAYFUL, TIRED, SULKING }
const KIND_NAMES: Array[String] = ["content", "playful", "tired", "sulking"]

var sulk_start := 15.0
var sulk_end := 25.0
var sulk_seconds := 120.0  # how long a sulk in the log lasts (real seconds)
var tired_energy := 20.0
var playful_fun := 70.0
var sulking := false

var _recover_rate := 0.0  # added to every meter per second while sulking in the log


## Reads [mood] (and [tired] energy) from tuning.cfg.
static func from_tuning(cfg: ConfigFile) -> Mood:
	var md := Mood.new()
	md.sulk_start = float(cfg.get_value("mood", "sulk_start", md.sulk_start))
	md.sulk_end = maxf(md.sulk_start, float(cfg.get_value("mood", "sulk_end", md.sulk_end)))
	md.sulk_seconds = maxf(1.0, float(cfg.get_value("mood", "sulk_seconds", md.sulk_seconds)))
	md.playful_fun = float(cfg.get_value("mood", "playful_fun", md.playful_fun))
	md.tired_energy = float(cfg.get_value("tired", "energy", md.tired_energy))
	return md


func is_tired(m: Meters) -> bool:
	return m.get_meter("energy") <= tired_energy


func is_playful(m: Meters) -> bool:
	return m.get_meter("fun") >= playful_fun


## Random hiding (plan Phase 5 step 4) only happens while content or playful
## (not tired or sulking).
func can_hide(m: Meters) -> bool:
	var k := pick(m)
	return k == Kind.CONTENT or k == Kind.PLAYFUL


## Starts or ends sulking from Happiness. Returns true if it changed.
func update(m: Meters) -> bool:
	var was := sulking
	var h := m.happiness()
	sulking = h < sulk_end if sulking else h <= sulk_start
	return sulking != was


## The mood that decides what the pet does (sulking beats tired beats playful).
func pick(m: Meters) -> Kind:
	if sulking:
		return Kind.SULKING
	if is_tired(m):
		return Kind.TIRED
	if is_playful(m):
		return Kind.PLAYFUL
	return Kind.CONTENT


## It's in the log: sets the refill speed so Happiness gets from where it is now
## to sulk_end in sulk_seconds.
func start_recovery(m: Meters) -> void:
	_recover_rate = maxf(0.0, sulk_end - m.happiness()) / sulk_seconds


## While sulking in the log: every meter goes up a bit (the sulk ends once
## update() sees Happiness at sulk_end).
func recover(m: Meters, seconds: float) -> void:
	if not sulking or seconds <= 0.0:
		return
	if _recover_rate <= 0.0:
		start_recovery(m)
	for n in Meters.NAMES:
		m.set_meter(n, m.get_meter(n) + _recover_rate * seconds)


## Food or the ball offered: the sulk's over. Meters fill evenly up to
## Happiness sulk_end (if they're below it), so it doesn't sulk again right away.
func cheer_up(m: Meters) -> void:
	Mood.fill_to(m, sulk_end)
	sulking = false
	_recover_rate = 0.0


## Raises every meter by the same amount until Happiness is at least `target`
## (meters already at 100 can't go higher, so the others share the rest).
static func fill_to(m: Meters, target: float) -> void:
	for i in Meters.NAMES.size():
		var need := target - m.happiness()
		if need <= 0.0001:
			return
		var room: Array[String] = []
		for n in Meters.NAMES:
			if m.get_meter(n) < 100.0:
				room.append(n)
		if room.is_empty():
			return
		var add := need * Meters.NAMES.size() / room.size()
		for n in room:
			m.set_meter(n, m.get_meter(n) + add)


## New pet: not sulking.
func reset() -> void:
	sulking = false
	_recover_rate = 0.0
