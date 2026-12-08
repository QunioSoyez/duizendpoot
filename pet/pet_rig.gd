class_name PetRig
extends Node2D
## Builds one form of the pet from its form.json + SpriteFrames (SPEC §2, §5):
## tail at the back, segments last to first, head in front.
## Everything in here is in ART pixels, drawn facing left with the head frame's
## top-left at (0, 0). The Pet window scales it (2x) and mirrors it to face right.
##
## "Pieces" are numbered from the front: 0 = head, 1..N = segments, N+1 = tail.

const PALETTE_SHADER := preload("res://pet/palette_swap.gdshader")
const WHITE_SHADER := preload("res://pet/white_tint.gdshader")

var form := 0
var seg_count := 0
var base_segments := 6
var max_grown := 10
var real_art: Array = []
var rest_anim := "idle"  # head animation it goes back to after a one-off ("sleep" while asleep)
var head: AnimatedSprite2D
var tail: AnimatedSprite2D
var segments: Array[AnimatedSprite2D] = []  # [0] is right behind the head

var _pitch := 4
var _neck := Vector2.ZERO
var _center := Vector2.ZERO
var _joint := Vector2.ZERO
var _head_size := Vector2.ZERO
var _seg_size := Vector2.ZERO
var _tail_size := Vector2.ZERO
var _walk_frames := 1
var _base_pos: Array[Vector2] = []  # flat (unposed) top-left of every piece
var _sizes: Array[Vector2] = []     # frame size of every piece
var _attach_x: Array[float] = []    # x of each piece's attach point (head = its centre)
var _mats: Array[ShaderMaterial] = []  # the two segment palette materials
var _white_mat: ShaderMaterial         # head + tail, only once set_white() is used


## (Re)builds the pet for a form with seg_total segments (base + grown).
func build(form_index: int, seg_total: int) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	segments.clear()
	form = form_index
	seg_count = seg_total

	var dir_path := "res://art/forms/form%d" % form
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir_path + "/form.json"))
	var frames: SpriteFrames = load("%s/form%d_frames.tres" % [dir_path, form])
	real_art = j.get("real_art", [])
	base_segments = int(j["base_segments"])
	max_grown = int(j["max_grown"])
	_pitch = int(j["pitch"])
	_neck = _vec(j["head"]["neck"])
	_head_size = _vec(j["head"]["frame"])
	_center = _vec(j["segment"]["center"])
	_seg_size = _vec(j["segment"]["frame"])
	_joint = _vec(j["tail"]["joint"])
	_tail_size = _vec(j["tail"]["frame"])
	_walk_frames = int(j["segment"]["anims"]["walk"]["frames"])

	# Two shared materials: even segments get color set 0, odd get set 1.
	var key: Array = j["band_palettes"]["key"]
	var sets: Array = j["band_palettes"]["sets"]
	var mats: Array[ShaderMaterial] = [_palette_material(key, sets[0]),
		_palette_material(key, sets[1 % sets.size()])]
	_mats = mats
	_white_mat = null

	# Flat layout (same math as spike/art_test.gd).
	_base_pos.clear()
	_sizes.clear()
	_attach_x.clear()
	_base_pos.append(Vector2.ZERO)
	_sizes.append(_head_size)
	_attach_x.append(_head_size.x / 2.0)
	for i in seg_count:
		var c := _neck + Vector2(i * _pitch, 0)
		_base_pos.append(c - _center)
		_sizes.append(_seg_size)
		_attach_x.append(c.x)
	var tail_at := _neck + Vector2(seg_count * _pitch, 0)
	_base_pos.append(tail_at - _joint)
	_sizes.append(_tail_size)
	_attach_x.append(tail_at.x)

	# Draw order: later children are drawn on top.
	tail = _sprite(frames, "tail_idle")
	add_child(tail)
	segments.resize(seg_count)
	for i in range(seg_count - 1, -1, -1):
		var s := _sprite(frames, "segment_idle")
		s.material = mats[i % 2]
		segments[i] = s
		add_child(s)
	head = _sprite(frames, "head_idle")
	head.animation_finished.connect(_play_rest)
	add_child(head)
	apply_pose(PackedInt32Array())
	if rest_anim != "idle":
		_play_rest()


func piece_count() -> int:
	return seg_count + 2


## How far behind the head's centre each piece's attach point sits (art px).
func piece_distance(k: int) -> float:
	return _attach_x[k] - _attach_x[0]


## Centre of the head frame (art px).
## Head frame size (art px).
func head_size() -> Vector2:
	return _head_size


func head_center() -> Vector2:
	return _head_size / 2.0


## Bounding box of the flat (unposed) body (art px).
func flat_rect() -> Rect2:
	var r := Rect2(_base_pos[0], _sizes[0])
	for k in range(1, _base_pos.size()):
		r = r.merge(Rect2(_base_pos[k], _sizes[k]))
	return r


## Frame rect of piece k moved down by dy art px.
func piece_rect(k: int, dy: int) -> Rect2:
	return Rect2(_base_pos[k] + Vector2(0, dy), _sizes[k])


## Shows or hides one piece (0 = head, 1..N = segments, N+1 = tail); used while
## crawling into or out of the log.
func set_piece_visible(k: int, on: bool) -> void:
	_piece(k).visible = on


## Shows every piece again.
func show_all_pieces() -> void:
	for k in piece_count():
		_piece(k).visible = true


func _piece(k: int) -> AnimatedSprite2D:
	if k == 0:
		return head
	if k <= seg_count:
		return segments[k - 1]
	return tail


## Moves each piece up/down by offsets[k] art px (missing entries = 0).
func apply_pose(offsets: PackedInt32Array) -> void:
	var pieces: Array[AnimatedSprite2D] = [head]
	pieces.append_array(segments)
	pieces.append(tail)
	for k in pieces.size():
		var dy := offsets[k] if k < offsets.size() else 0
		pieces[k].position = _base_pos[k] + Vector2(0, dy)


## Leg wave: every segment plays the same walk cycle, each step frames behind
## the one in front. clock counts walk frames; walking=false rests the legs.
func set_legs(clock: float, walking: bool, step: int) -> void:
	for i in seg_count:
		var s := segments[i]
		if walking:
			if s.animation != &"segment_walk":
				s.animation = &"segment_walk"
			s.frame = posmod(int(clock) - i * step, _walk_frames)
		elif s.animation != &"segment_idle":
			s.animation = &"segment_idle"
			s.frame = 0


## Plays a head animation only if its art is real (placeholders would flash
## numbered boxes); otherwise stays on idle. Returns true if it played.
func play_head(anim: String) -> bool:
	if not real_art.has("head_" + anim):
		return false
	head.play("head_" + anim)
	return true


## 0 = normal colours, 1 = white silhouette (evolution screen, design §5.5).
func set_white(amount: float) -> void:
	if _white_mat == null:
		_white_mat = ShaderMaterial.new()
		_white_mat.shader = WHITE_SHADER
		head.material = _white_mat
		tail.material = _white_mat
	_white_mat.set_shader_parameter("white", amount)
	for m in _mats:
		m.set_shader_parameter("white", amount)


## Sets the head's resting animation ("idle", or "sleep" while asleep) and shows it.
func set_rest(anim: String) -> void:
	rest_anim = anim
	_play_rest()


func _play_rest() -> void:
	var a := "head_" + rest_anim
	head.play(a if real_art.has(a) else "head_idle")


func _sprite(frames: SpriteFrames, anim: String) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames
	s.centered = false
	s.animation = anim
	return s


func _palette_material(key: Array, set_colors: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PALETTE_SHADER
	for i in 3:
		var kc := Color(key[i])
		var sc := Color(set_colors[i])
		m.set_shader_parameter("key%d" % i, Vector3(kc.r, kc.g, kc.b))
		m.set_shader_parameter("set%d" % i, Vector3(sc.r, sc.g, sc.b))
	return m


static func _vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))
