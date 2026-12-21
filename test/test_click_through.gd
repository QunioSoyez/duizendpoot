extends GutTest
## Windows that must never take clicks away from the desktop (Dec 20 bug: Godot's main
## window sat over the Recycle Bin). mouse_passthrough alone isn't enough on Windows: it
## only passes clicks to our own windows, so these need a clickable shape off the window.


## True if the shape covers no part of a window of this size.
func _shape_is_off_window(shape: PackedVector2Array, window_size: Vector2i) -> bool:
	if shape.size() < 3:
		return false  # no shape = the whole window takes clicks
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		box = box.expand(p)
	return not box.intersects(Rect2(Vector2.ZERO, window_size))


func test_main_window_takes_no_clicks() -> void:
	var root := get_window()
	var was := [root.size, root.position, root.mouse_passthrough, root.mouse_passthrough_polygon]
	var main: Node = autofree(load("res://main/main.gd").new())
	main._make_unclickable(root)
	assert_true(_shape_is_off_window(root.mouse_passthrough_polygon, root.size),
		"main window (%s) must not be clickable" % root.size)
	root.size = was[0]
	root.position = was[1]
	root.mouse_passthrough = was[2]
	root.mouse_passthrough_polygon = was[3]


func test_pet_in_the_log_takes_no_clicks() -> void:
	var pet := Pet.new()
	add_child_autofree(pet)
	pet._update_click_shape(pet._body_offsets())
	assert_false(_shape_is_off_window(pet.mouse_passthrough_polygon, pet.size), "out: clickable")
	pet.home_step = Pet.HomeStep.INSIDE
	pet._update_click_shape(pet._body_offsets())
	assert_true(_shape_is_off_window(pet.mouse_passthrough_polygon, pet.size), "inside: not clickable")
	pet.home_step = Pet.HomeStep.NONE
	pet._update_click_shape(pet._body_offsets())
	assert_false(_shape_is_off_window(pet.mouse_passthrough_polygon, pet.size), "back out: clickable again")
