class_name XpMath
extends RefCounted
## XP -> form and grown segments (design §5.4). Segments are never saved on
## their own; they always come from XP, so they can't get out of step.
## Defaults: 100 / 150 / 200 XP per segment, 10 / 10 / 15 segments per form,
## so the forms start at 0 / 1000 / 2500 XP and the pet is fully grown at 5500.
## Pure math, unit tested in test/test_xp_math.gd.

var per_segment: Array[int] = []
var segments_per_form: Array[int] = []
var starts: Array[int] = []  # XP where each form begins
var max_xp := 0


func _init(per_seg: Array = [100, 150, 200], segs: Array = [10, 10, 15]) -> void:
	for v in per_seg:
		per_segment.append(maxi(1, int(v)))
	for v in segs:
		segments_per_form.append(maxi(1, int(v)))
	var at := 0
	for f in form_count():
		starts.append(at)
		at += per_segment[f] * segments_per_form[f]
	max_xp = at


static func from_tuning(cfg: ConfigFile) -> XpMath:
	return XpMath.new(cfg.get_value("xp", "per_segment", [100, 150, 200]),
		cfg.get_value("xp", "segments_per_form", [10, 10, 15]))


func form_count() -> int:
	return mini(per_segment.size(), segments_per_form.size())


func last_form() -> int:
	return form_count() - 1


func clamp_xp(xp: int) -> int:
	return clampi(xp, 0, max_xp)


## The last form whose start XP is at or below xp.
func form_of(xp: int) -> int:
	xp = clamp_xp(xp)
	var f := 0
	for i in form_count():
		if starts[i] <= xp:
			f = i
	return f


## New segments grown in the current form.
func segments_of(xp: int) -> int:
	xp = clamp_xp(xp)
	var f := form_of(xp)
	return mini((xp - starts[f]) / per_segment[f], segments_per_form[f])


## XP at the moment a form reaches a segment count.
func xp_for(form: int, segs: int) -> int:
	form = clampi(form, 0, last_form())
	return clamp_xp(starts[form] + segs * per_segment[form])


func is_fully_grown(xp: int) -> bool:
	return xp >= max_xp


## XP earned toward the next segment, and what that segment costs.
func progress(xp: int) -> Vector2i:
	xp = clamp_xp(xp)
	var f := form_of(xp)
	if is_fully_grown(xp):
		return Vector2i(per_segment[f], per_segment[f])
	return Vector2i(xp - xp_for(f, segments_of(xp)), per_segment[f])


## XP for one more segment. The 10th segment of form 0 or 1 lands exactly on
## the next form's start, which is the evolution.
func plus_segment(xp: int) -> int:
	xp = clamp_xp(xp)
	return xp_for(form_of(xp), segments_of(xp) + 1)


## XP for one segment less. With no grown segments left it drops to the
## previous form with all but one of its segments (design: de-evolve with 9).
func minus_segment(xp: int) -> int:
	xp = clamp_xp(xp)
	var f := form_of(xp)
	var s := segments_of(xp)
	if is_fully_grown(xp):
		return xp_for(f, s - 1)
	if xp > xp_for(f, s):
		return xp_for(f, s)  # part-way into a segment: back to its start
	if s > 0:
		return xp_for(f, s - 1)
	if f > 0:
		return xp_for(f - 1, segments_per_form[f - 1] - 1)
	return 0
