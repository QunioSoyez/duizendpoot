## THROWAWAY Phase 1 check: plays a form's SpriteFrames in a normal window.
## Top: the pet assembled from form.json (head + 6 segments + tail), walking back and forth.
## Bottom: every animation in the form, labeled.
## Run from the repo root:
##   Godot_v4.6.2-stable_win64_console.exe --path . res://spike/art_test.tscn
extends Node2D

const FORM := 0
const SCALE := 2
const SEGMENTS := 6
const SPEED := 40.0  # screen px per second

var pet := Node2D.new()
var pet_length := 0.0
var dir := -1


func _ready() -> void:
	var win := get_window()
	win.borderless = false
	win.unfocusable = false
	win.always_on_top = false
	win.size = Vector2i(1000, 520)
	win.title = "Duizendpoot art test (form %d)" % FORM
	get_viewport().transparent_bg = false
	RenderingServer.set_default_clear_color(Color("#eef0f3"))

	var dir_path := "res://art/forms/form%d" % FORM
	var j = JSON.parse_string(FileAccess.get_file_as_string(dir_path + "/form.json"))
	var frames: SpriteFrames = load("%s/form%d_frames.tres" % [dir_path, FORM])
	_build_pet(j, frames)
	_build_gallery(frames)


func _sprite(frames: SpriteFrames, anim: String, pos: Vector2) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames
	s.centered = false
	s.position = pos
	s.play(anim)
	return s


func _build_pet(j: Dictionary, frames: SpriteFrames) -> void:
	var pitch := int(j["pitch"])
	var neck := Vector2(j["head"]["neck"][0], j["head"]["neck"][1])
	var center := Vector2(j["segment"]["center"][0], j["segment"]["center"][1])
	var joint := Vector2(j["tail"]["joint"][0], j["tail"]["joint"][1])
	var last_center := neck + Vector2((SEGMENTS - 1) * pitch, 0)
	# Draw order: tail at the back, segments last to first, head in front (SPEC §2).
	pet.add_child(_sprite(frames, "tail_idle", last_center + Vector2(pitch, 0) - joint))
	for i in range(SEGMENTS - 1, -1, -1):
		var seg := _sprite(frames, "segment_walk", neck + Vector2(i * pitch, 0) - center)
		seg.set_frame_and_progress(posmod(-i, 6), 0.0)  # 1 frame behind the one in front
		var set_colors: Array = j["band_palettes"]["sets"][i % 2]
		seg.material = _palette_material(j["band_palettes"]["key"], set_colors)
		pet.add_child(seg)
	pet.add_child(_sprite(frames, "head_idle", Vector2.ZERO))
	pet_length = (last_center.x + pitch - joint.x + float(j["tail"]["frame"][0])) * SCALE
	pet.scale = Vector2(SCALE, SCALE)
	pet.position = Vector2(600, 60)
	add_child(pet)


func _palette_material(key: Array, set_colors: Array) -> ShaderMaterial:
	# Minimal stand-in for the Phase 2 palette-swap shader.
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec3 k0; uniform vec3 k1; uniform vec3 k2;
uniform vec3 s0; uniform vec3 s1; uniform vec3 s2;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (distance(c.rgb, k0) < 0.01) c.rgb = s0;
	else if (distance(c.rgb, k1) < 0.01) c.rgb = s1;
	else if (distance(c.rgb, k2) < 0.01) c.rgb = s2;
	COLOR = c;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	for i in 3:
		var kc := Color(key[i])
		var sc := Color(set_colors[i])
		m.set_shader_parameter("k%d" % i, Vector3(kc.r, kc.g, kc.b))
		m.set_shader_parameter("s%d" % i, Vector3(sc.r, sc.g, sc.b))
	return m


func _build_gallery(frames: SpriteFrames) -> void:
	var x := 20.0
	var y := 200.0
	for anim in frames.get_animation_names():
		var s := _sprite(frames, anim, Vector2(x, y))
		s.scale = Vector2(3, 3)
		add_child(s)
		var label := Label.new()
		label.text = anim
		label.position = Vector2(x, y + 72)
		label.add_theme_color_override("font_color", Color.BLACK)
		label.add_theme_font_size_override("font_size", 12)
		add_child(label)
		x += 120.0
		if x > 900.0:
			x = 20.0
			y += 110.0


func _process(delta: float) -> void:
	pet.position.x += dir * SPEED * delta
	if dir < 0 and pet.position.x < 20:
		dir = 1
		pet.scale.x = -SCALE
		pet.position.x += pet_length
	elif dir > 0 and pet.position.x > 980:
		dir = -1
		pet.scale.x = SCALE
		pet.position.x -= pet_length
