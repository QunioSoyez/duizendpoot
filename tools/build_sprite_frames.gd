## Builds art/forms/formN/formN_frames.tres from each form's form.json and sheets (art/SPEC.md §5).
## Animations are named <piece>_<anim>, e.g. "head_blink", "segment_walk", "tail_wag".
## Run from the repo root (after the PNGs are imported):
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . --script res://tools/build_sprite_frames.gd
extends SceneTree

const FORMS_DIR := "res://art/forms"
const PIECES := ["head", "segment", "tail"]


func _init() -> void:
	var errors := 0
	for form_name in DirAccess.get_directories_at(FORMS_DIR):
		errors += _build(FORMS_DIR + "/" + form_name)
	print("SpriteFrames builder: done, %d error(s)" % errors)
	quit(1 if errors > 0 else 0)


func _build(dir: String) -> int:
	var form_json = JSON.parse_string(FileAccess.get_file_as_string(dir + "/form.json"))
	if form_json == null:
		push_error("Can't read %s/form.json" % dir)
		return 1
	var errors := 0
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for piece in PIECES:
		var fw := int(form_json[piece]["frame"][0])
		var fh := int(form_json[piece]["frame"][1])
		var anims: Dictionary = form_json[piece]["anims"]
		for anim in anims:
			var anim_name := "%s_%s" % [piece, anim]
			var count := int(anims[anim]["frames"])
			var tex: Texture2D = load("%s/%s.png" % [dir, anim_name])
			if tex == null:
				push_error("Missing %s/%s.png" % [dir, anim_name])
				errors += 1
				continue
			if tex.get_width() != fw * count or tex.get_height() != fh:
				push_error("%s/%s.png is %dx%d, form.json expects %dx%d (%d frames of %dx%d)" % [
					dir, anim_name, tex.get_width(), tex.get_height(), fw * count, fh, count, fw, fh])
				errors += 1
				continue
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, maxf(float(anims[anim]["fps"]), 1.0))
			frames.set_animation_loop(anim_name, bool(anims[anim]["loop"]))
			for i in count:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * fw, 0, fw, fh)
				frames.add_frame(anim_name, atlas)
	var out := "%s/%s_frames.tres" % [dir, dir.get_file()]
	var err := ResourceSaver.save(frames, out)
	if err != OK:
		push_error("Couldn't save %s (error %d)" % [out, err])
		return errors + 1
	print("  %s: %d animations" % [out, frames.get_animation_names().size()])
	return errors
