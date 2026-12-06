extends Node2D
## THROWAWAY Phase 0 spike (v3 + v4): system tray icon, hiding the taskbar button,
## display scaling, and (v4) roaming across ALL monitors with mixed scale. The pet lives in its OWN child Window (like the real app
## will); the main (root) window is made unfocusable and tucked out of the way.
##
## Variants (user args after "--"):
##   --root=tiny     (default) root window shrunk to 1x1, click-through
##   --root=min      root window minimized
##   --root=hide     root window hidden
##   --pet-focus     let the pet window take focus (default: unfocusable)
##   --transient     make the pet window owned by the root (errors: always-on-top
##                   windows can't be transient on Windows)
##   --no-toolwin    skip the PowerShell "tool window" fix (taskbar button stays)
## Controls: left-drag the blob, right-click toggles chasing.
## Tray icon (by the clock): right-click for Hide/Show pet, Print scale info, Quit.

const RADIUS := 48.0
const WIN_SIZE := Vector2i(128, 128)
const STOP_DIST := 90.0  # chase stops this far from the cursor

enum Menu { TOGGLE_PET, SCALE_INFO, QUIT }

var opts := {"root": "tiny", "pet_focus": false, "transient": false, "toolwin": true}
var pet_win: Window
var pet_view: PetView
var tray: StatusIndicator
var tray_menu: PopupMenu
var pet_screen := Vector2.ZERO   # pet centre in SCREEN coordinates
var area := Rect2i()             # primary monitor work area (root window tuck spot)
var screens: Array[Rect2i] = []  # usable rect of every monitor (v4)
var layout_timer := 0.0
var last_screen := -1
var chasing := true
var dragging := false
var print_timer := 0.0
var toolwin_proc := {}  # PowerShell helper (stdio, stderr, pid) while it runs


class PetView extends Node2D:
	var spike

	func _draw() -> void:
		var centre := Vector2(WIN_SIZE) / 2.0
		var c := Color(0.55, 0.85, 0.2) if spike.chasing else Color(0.2, 0.6, 0.9)
		draw_circle(centre, RADIUS * 0.8, c)
		draw_circle(centre + Vector2(-12, -8), 7, Color.BLACK)
		draw_circle(centre + Vector2(12, -8), 7, Color.BLACK)
		# Small cross at the exact centre: while dragging it should sit under the cursor tip.
		draw_line(centre - Vector2(4, 0), centre + Vector2(4, 0), Color.RED, 1.0)
		draw_line(centre - Vector2(0, 4), centre + Vector2(0, 4), Color.RED, 1.0)


func _ready() -> void:
	_parse_args()
	print("Spike v3 started. Options: ", opts)
	area = DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	pet_screen = Vector2(area.position + area.size / 2)
	_read_layout(true)
	Engine.max_fps = 60
	_make_pet_window()
	_make_tray()
	_tuck_root_window.call_deferred()
	_print_scale_info()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--root="):
			opts.root = a.get_slice("=", 1)
		elif a == "--pet-focus":
			opts.pet_focus = true
		elif a == "--transient":
			opts.transient = true
		elif a == "--no-toolwin":
			opts.toolwin = false


func _tuck_root_window() -> void:
	var root := get_window()
	root.mouse_passthrough = true
	match opts.root:
		"min":
			root.mode = Window.MODE_MINIMIZED
		"hide":
			root.visible = false
		_:
			root.size = Vector2i(1, 1)
			root.position = area.position
	print("Root window tucked (%s). unfocusable=%s" % [opts.root, root.unfocusable])
	if opts.toolwin and opts.root != "hide":
		_apply_tool_window_style()


func _apply_tool_window_style() -> void:
	# Spike only: hand the main window's handle (HWND) to a PowerShell helper that
	# sets the Windows "tool window" style (no taskbar button, no Alt+Tab entry).
	# Must NOT wait for it: the helper's hide/show calls need Godot's window to keep
	# answering messages, so waiting here deadlocks (that froze the last run).
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,
		get_window().get_window_id())
	var ps1 := ProjectSettings.globalize_path("res://spike/set_tool_window.ps1")
	toolwin_proc = OS.execute_with_pipe("powershell.exe", ["-NoProfile", "-ExecutionPolicy",
		"Bypass", "-File", ps1, "-Hwnd", str(hwnd)], false)
	toolwin_proc["started_ms"] = Time.get_ticks_msec()
	print("Tool-window fix: started helper for hwnd=%d  pid=%s" % [hwnd, toolwin_proc.get("pid")])


func _poll_tool_window_helper() -> void:
	if toolwin_proc.is_empty() or OS.is_process_running(toolwin_proc.pid):
		return
	# Only stdout: reading the already-closed stderr pipe prints a harmless engine error.
	var out: String = toolwin_proc.stdio.get_as_text()
	print("Tool-window fix: helper done after %d ms  exit=%d  %s" % [
		Time.get_ticks_msec() - toolwin_proc.started_ms,
		OS.get_process_exit_code(toolwin_proc.pid), out.strip_edges()])
	toolwin_proc = {}


func _make_pet_window() -> void:
	pet_win = Window.new()
	pet_win.title = "Duizendpoot pet"
	pet_win.borderless = true
	pet_win.transparent = true
	pet_win.transparent_bg = true
	pet_win.always_on_top = true
	pet_win.unresizable = true
	pet_win.unfocusable = not opts.pet_focus
	pet_win.transient = opts.transient
	pet_win.size = WIN_SIZE
	pet_win.position = Vector2i(pet_screen) - WIN_SIZE / 2
	pet_view = PetView.new()
	pet_view.spike = self
	pet_win.add_child(pet_view)
	pet_win.window_input.connect(_on_pet_input)
	add_child(pet_win)
	pet_win.mouse_passthrough_polygon = _blob_polygon()


func _blob_polygon() -> PackedVector2Array:
	var centre := Vector2(WIN_SIZE) / 2.0
	var r := RADIUS * 0.8 + 4.0
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(centre + Vector2(cos(a), sin(a)) * r)
	return pts


func _make_tray() -> void:
	tray_menu = PopupMenu.new()
	tray_menu.add_item("Hide pet", Menu.TOGGLE_PET)
	tray_menu.add_item("Print scale info", Menu.SCALE_INFO)
	tray_menu.add_separator()
	tray_menu.add_item("Quit", Menu.QUIT)
	tray_menu.id_pressed.connect(_on_menu)
	add_child(tray_menu)

	tray = StatusIndicator.new()
	tray.tooltip = "Duizendpoot (spike v3)"
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://spike/tray_icon.png"))
	tray.icon = ImageTexture.create_from_image(img)
	tray.pressed.connect(_on_tray_pressed)
	add_child(tray)
	tray.menu = tray.get_path_to(tray_menu)
	print("Tray icon created.")


func _on_tray_pressed(button: int, pos: Vector2i) -> void:
	print("Tray icon clicked: button %d at %s" % [button, pos])


func _on_menu(id: int) -> void:
	match id:
		Menu.TOGGLE_PET:
			pet_win.visible = not pet_win.visible
			tray_menu.set_item_text(tray_menu.get_item_index(Menu.TOGGLE_PET),
				"Hide pet" if pet_win.visible else "Show pet")
			print("Pet visible: ", pet_win.visible)
		Menu.SCALE_INFO:
			_print_scale_info()
		Menu.QUIT:
			print("Quit from tray menu.")
			get_tree().quit()


func _print_scale_info() -> void:
	var s := DisplayServer.get_primary_screen()
	print("--- Scale info ---")
	print("screen size: %s  position: %s  usable: %s" % [DisplayServer.screen_get_size(s),
		DisplayServer.screen_get_position(s), DisplayServer.screen_get_usable_rect(s)])
	print("dpi: %d  scale: %s  max scale: %s" % [DisplayServer.screen_get_dpi(s),
		DisplayServer.screen_get_scale(s), DisplayServer.screen_get_max_scale()])
	print("mouse: %s  pet window pos: %s  size: %s" % [DisplayServer.mouse_get_position(),
		pet_win.position, pet_win.size])
	print("native windows: ", DisplayServer.get_window_list())


func _read_layout(verbose := false) -> void:
	# v4: re-read every monitor's usable area (also catches scale changes while running).
	var fresh: Array[Rect2i] = []
	for i in DisplayServer.get_screen_count():
		fresh.append(DisplayServer.screen_get_usable_rect(i))
	if fresh != screens or verbose:
		screens = fresh
		print("--- Screen layout (%d screens, primary %d) ---" % [screens.size(),
			DisplayServer.get_primary_screen()])
		for i in screens.size():
			print("  screen %d: usable %s  dpi %d" % [i, screens[i], DisplayServer.screen_get_dpi(i)])


func _screen_at(p: Vector2) -> int:
	for i in screens.size():
		if Rect2(screens[i]).has_point(p):
			return i
	return -1


func _keep_on_a_screen(p: Vector2, fallback: Vector2) -> Vector2:
	# The pet may go anywhere a real screen is. It only keeps back from an edge when
	# there's no screen on the other side of that edge (the outer edges of the desk),
	# so it can cross freely between monitors that touch.
	var half := Vector2(WIN_SIZE) / 2.0
	var i := _screen_at(p)
	if i == -1:
		# In a gap between monitors (or off the desk): pull it onto the screen under
		# the cursor (or the primary screen).
		i = _screen_at(fallback)
		if i == -1:
			i = DisplayServer.get_primary_screen()
		var rr := Rect2(screens[i])
		return p.clamp(rr.position + half, rr.end - half)
	var r := Rect2(screens[i])
	if _screen_at(Vector2(p.x + half.x, p.y)) == -1:
		p.x = minf(p.x, r.end.x - half.x)
	if _screen_at(Vector2(p.x - half.x, p.y)) == -1:
		p.x = maxf(p.x, r.position.x + half.x)
	if _screen_at(Vector2(p.x, p.y + half.y)) == -1:
		p.y = minf(p.y, r.end.y - half.y)
	if _screen_at(Vector2(p.x, p.y - half.y)) == -1:
		p.y = maxf(p.y, r.position.y + half.y)
	return p


func _process(delta: float) -> void:
	var mouse_screen := Vector2(DisplayServer.mouse_get_position())
	if dragging:
		pet_screen = mouse_screen
	elif chasing:
		var to := mouse_screen - pet_screen
		if to.length() > STOP_DIST:
			pet_screen += to.normalized() * minf(220.0 * delta, to.length())

	layout_timer += delta
	if layout_timer >= 2.0:
		layout_timer = 0.0
		_read_layout()
	pet_screen = _keep_on_a_screen(pet_screen, mouse_screen)
	pet_win.position = Vector2i(pet_screen) - WIN_SIZE / 2

	var now_screen := _screen_at(pet_screen)
	if now_screen != last_screen:
		print("Pet now on screen %d (dpi %d). pet window size: %s" % [now_screen,
			DisplayServer.screen_get_dpi(maxi(now_screen, 0)), pet_win.size])
		last_screen = now_screen
	if pet_win.size != WIN_SIZE:
		# Windows may resize a window when it crosses to a monitor with another scale.
		print("Windows resized the pet window to %s; setting it back to %s" % [pet_win.size, WIN_SIZE])
		pet_win.size = WIN_SIZE

	_poll_tool_window_helper()
	print_timer += delta
	if print_timer >= 5.0:
		print_timer = 0.0
		print("chase:%s  drag:%s  mouse:%s  pet win:%s  fps:%d" % [chasing, dragging,
			mouse_screen, pet_win.position, Engine.get_frames_per_second()])
	pet_view.queue_redraw()


func _on_pet_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	var on_blob := mb.position.distance_to(Vector2(WIN_SIZE) / 2.0) <= RADIUS
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and on_blob:
			dragging = true
			print("Drag start. mouse:%s  pet centre:%s" % [DisplayServer.mouse_get_position(), pet_screen])
		elif not mb.pressed and dragging:
			dragging = false
			print("Drag end.")
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and on_blob:
		chasing = not chasing
		print("Chasing: ", chasing)
