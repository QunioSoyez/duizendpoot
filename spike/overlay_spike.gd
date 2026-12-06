extends Node2D
## THROWAWAY Phase 0 spike (v2): a SMALL transparent window that moves with the pet.
## No passthrough polygon: everything outside this little window is naturally
## clickable. Checks: transparency, no gray edge while moving, global mouse,
## dragging, FPS/CPU. Status prints to the console every 2 seconds.
## Controls: left-drag the blob, right-click toggles chasing, double-click quits.

const RADIUS := 48.0
const WIN_SIZE := Vector2i(128, 128)
const STOP_DIST := 90.0  # chase stops this far from the cursor

var pet_screen := Vector2.ZERO   # pet centre in SCREEN coordinates
var area := Rect2i()             # primary monitor work area
var chasing := true
var dragging := false
var print_timer := 0.0


func _ready() -> void:
	var win := get_window()
	get_viewport().transparent_bg = true
	area = DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	win.size = WIN_SIZE
	pet_screen = Vector2(area.position + area.size / 2)
	_move_window()
	_set_click_shape()
	Engine.max_fps = 60
	print("Spike v2 started. Work area: ", area)


func _process(delta: float) -> void:
	var mouse_screen := Vector2(DisplayServer.mouse_get_position())

	if dragging:
		pet_screen = mouse_screen
	elif chasing:
		var to := mouse_screen - pet_screen
		if to.length() > STOP_DIST:
			pet_screen += to.normalized() * minf(220.0 * delta, to.length())

	var half := Vector2(WIN_SIZE) / 2.0
	pet_screen = pet_screen.clamp(Vector2(area.position) + half,
		Vector2(area.position + area.size) - half)
	_move_window()

	print_timer += delta
	if print_timer >= 2.0:
		print_timer = 0.0
		print("chase:%s  focus:%s  mouse:%s  win:%s  fps:%d" % [chasing,
			get_window().has_focus(), mouse_screen, get_window().position,
			Engine.get_frames_per_second()])
	queue_redraw()


func _move_window() -> void:
	get_window().position = Vector2i(pet_screen) - WIN_SIZE / 2


func _set_click_shape() -> void:
	# Blob-shaped clickable area inside the small window. It's fixed relative to
	# the window, so it never changes while the pet moves. Clicks on the window's
	# transparent corners pass through to the desktop.
	var centre := Vector2(WIN_SIZE) / 2.0
	var r := RADIUS * 0.8 + 4.0
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(centre + Vector2(cos(a), sin(a)) * r)
	get_window().mouse_passthrough_polygon = pts


func _draw() -> void:
	var centre := Vector2(WIN_SIZE) / 2.0
	var c := Color(0.55, 0.85, 0.2) if chasing else Color(0.2, 0.6, 0.9)
	draw_circle(centre, RADIUS * 0.8, c)
	draw_circle(centre + Vector2(-12, -8), 7, Color.BLACK)
	draw_circle(centre + Vector2(12, -8), 7, Color.BLACK)


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	var on_blob := mb.position.distance_to(Vector2(WIN_SIZE) / 2.0) <= RADIUS
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and mb.double_click and on_blob:
			print("Double-click: quitting spike.")
			get_tree().quit()
		elif mb.pressed and on_blob:
			dragging = true
		elif not mb.pressed:
			dragging = false
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and on_blob:
		chasing = not chasing
		print("Chasing: ", chasing)
