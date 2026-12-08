extends Node
## App entry point. Loads the game state (save + time away), creates the pet,
## the log home with the care toolbar, the meters panel and (dev builds) the debug panel, sets up the tray icon, and hides Godot's main window
## (shrunk to 1x1, click-through, "tool window" style so it has no taskbar
## button or Alt+Tab entry; design §4). The pet lives in its own child window.
## Run from the repo root:
##   C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --path .

const TUNING_PATH := "res://tuning.cfg"
const TRAY_ICON := "res://spike/tray_icon.png"  # until the real app icon (Phase 7)

enum Menu { TOGGLE_PET, METERS, CHASE, DEBUG, QUIT, HOME_DEV, RENAME }

var state: GameState
var pet: Pet
var home: Home
var toolbar: CareToolbar
var care_flow: CareFlow
var growth_flow: GrowthFlow
var rename_window: RenameWindow
var _placed_area := Rect2i()  # work area the home was last placed in
var meters_panel: MetersPanel
var debug_panel: DebugPanel
var tray: StatusIndicator
var tray_menu: PopupMenu
var toolwin_proc := {}  # PowerShell helper (stdio, stderr, pid) while it runs


func _ready() -> void:
	var tuning := ConfigFile.new()
	var err := tuning.load(TUNING_PATH)
	if err != OK:
		push_warning("Couldn't read %s (error %d); using built-in defaults." % [TUNING_PATH, err])
	Engine.max_fps = int(tuning.get_value("window", "max_fps", 60))

	state = GameState.new()
	state.name = "GameState"
	state.setup(tuning)
	add_child(state)

	var px := maxi(1, int(tuning.get_value("pet", "scale", 2)))
	home = Home.new()
	home.scale_px = px
	home.margin = Vector2i(int(tuning.get_value("home", "margin_x", 8)),
		int(tuning.get_value("home", "margin_y", 0)))
	home.blink_every = float(tuning.get_value("home", "blink_every", 5.0))
	home.blink_seconds = float(tuning.get_value("home", "blink_seconds", 0.15))
	add_child(home)
	toolbar = CareToolbar.new()
	toolbar.state = state
	toolbar.scale_px = px
	toolbar.gap = int(tuning.get_value("toolbar", "gap", 4))
	add_child(toolbar)
	# The pet window is created AFTER the log and toolbar so Windows stacks it on top
	# of them: it crawls into the hole in front of the log, not behind it. (Turning
	# always_on_top off and on to re-stack it froze the pet window's drawing.)
	pet = Pet.new()
	pet.tuning = tuning
	pet.start_form = state.form()
	pet.start_grown = state.segments()
	if not state.pending_neglect.is_empty():
		# Lost segments while away: start at the old length so the sad event can shrink it.
		pet.start_form = int(state.pending_neglect["from_form"])
		pet.start_grown = int(state.pending_neglect["from_segments"])
	add_child(pet)
	state.xp_changed.connect(func(_xp: int) -> void: pet.set_body(state.form(), state.segments()))
	_place_home()
	care_flow = CareFlow.new()
	care_flow.state = state
	care_flow.pet = pet
	care_flow.toolbar = toolbar
	care_flow.home = home
	care_flow.tuning = tuning
	care_flow.item_scale = maxi(1, int(tuning.get_value("pet", "item_scale", 1)))
	add_child(care_flow)
	home.clicked.connect(care_flow.on_log_clicked)
	growth_flow = GrowthFlow.new()
	growth_flow.state = state
	growth_flow.pet = pet
	growth_flow.home = home
	growth_flow.care_flow = care_flow
	growth_flow.toolbar = toolbar
	growth_flow.tuning = tuning
	add_child(growth_flow)
	pet.entered_home.connect(_on_pet_entered_home)

	meters_panel = MetersPanel.new()
	meters_panel.state = state
	meters_panel.visible = false
	add_child(meters_panel)
	pet.clicked.connect(_on_pet_clicked)
	meters_panel.close_pressed.connect(_toggle_meters)

	rename_window = RenameWindow.new()
	rename_window.state = state
	add_child(rename_window)

	if OS.is_debug_build():
		debug_panel = DebugPanel.new()
		debug_panel.state = state
		debug_panel.play_evolution.connect(func() -> void: growth_flow.play_evolution())
		debug_panel.visible = false
		add_child(debug_panel)

	_make_tray()
	pet.chase_changed.connect(_on_chase_changed)
	_tuck_root_window.call_deferred()


func _process(_delta: float) -> void:
	if pet.roam_area() != _placed_area:
		_place_home()  # work area changed (display scale, taskbar)
	if meters_panel.visible:
		meters_panel.follow(pet.screen_rect(), pet.roam_area())
	_poll_tool_window_helper()


func _place_home() -> void:
	_placed_area = pet.roam_area()
	home.place(_placed_area, toolbar.open_width())  # toolbar goes in the corner, right of the log
	toolbar.place(home.screen_rect())


## Quick click on the pet: (ignored while the evolution screen is up) wakes it if asleep; evolve-ready = starts the evolution
## (design §5.5); otherwise opens/closes the meters.
func _on_pet_clicked() -> void:
	if growth_flow.is_evolving():
		return
	if care_flow.try_wake():
		return
	if state.evolve_ready and not pet.in_home():
		meters_panel.visible = false
		growth_flow.start_evolution()
		return
	_toggle_meters()


func _toggle_meters() -> void:
	meters_panel.visible = not meters_panel.visible and pet.visible
	if meters_panel.visible:
		meters_panel.refresh()
		meters_panel.follow(pet.screen_rect(), pet.roam_area())


# ---------------------------------------------------------------- tray

func _make_tray() -> void:
	tray_menu = PopupMenu.new()
	tray_menu.add_item("Hide pet", Menu.TOGGLE_PET)
	tray_menu.add_item("Meters", Menu.METERS)
	tray_menu.add_item("Rename…", Menu.RENAME)
	tray_menu.add_check_item("Chase mouse", Menu.CHASE)
	tray_menu.set_item_checked(tray_menu.get_item_index(Menu.CHASE), pet.chase_on)
	if debug_panel != null:
		tray_menu.add_separator()
		tray_menu.add_item("Debug panel", Menu.DEBUG)
		tray_menu.add_item("Hide now / come out (dev)", Menu.HOME_DEV)
	tray_menu.add_separator()
	tray_menu.add_item("Quit", Menu.QUIT)
	tray_menu.id_pressed.connect(_on_menu)
	add_child(tray_menu)

	tray = StatusIndicator.new()
	tray.tooltip = "Duizendpoot"
	var img := Image.load_from_file(ProjectSettings.globalize_path(TRAY_ICON))
	tray.icon = ImageTexture.create_from_image(img)
	add_child(tray)
	tray.menu = tray.get_path_to(tray_menu)


func _on_menu(id: int) -> void:
	match id:
		Menu.TOGGLE_PET:
			if growth_flow.is_evolving():
				return
			var on := not pet.visible
			home.visible = on
			toolbar.visible = on
			pet.visible = on  # shown last so it stacks on top of the log and toolbar
			if not pet.visible:
				meters_panel.visible = false
			tray_menu.set_item_text(tray_menu.get_item_index(Menu.TOGGLE_PET),
				"Hide pet" if pet.visible else "Show pet")
		Menu.METERS:
			_toggle_meters()
		Menu.RENAME:
			rename_window.open(pet.roam_area())
		Menu.CHASE:
			pet.set_chase(not pet.chase_on)
		Menu.DEBUG:
			var area := pet.roam_area()
			debug_panel.position = area.position + (area.size - debug_panel.size) / 2
			debug_panel.show()
		Menu.HOME_DEV:
			_dev_home()
		Menu.QUIT:
			state.save_now()
			get_tree().quit()


## Dev (Phase 5 step 4): hide in the log now, or come out if hiding.
func _dev_home() -> void:
	meters_panel.visible = false
	care_flow.dev_hide()


func _on_pet_entered_home() -> void:
	meters_panel.visible = false
	home.set_occupied(true)


func _on_chase_changed(on: bool) -> void:
	tray_menu.set_item_checked(tray_menu.get_item_index(Menu.CHASE), on)


# ---------------------------------------------------------------- main window

func _tuck_root_window() -> void:
	var root := get_window()
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	root.mouse_passthrough = true
	root.size = Vector2i(1, 1)
	root.position = area.position
	_apply_tool_window_style()


func _apply_tool_window_style() -> void:
	# Stand-in until the Phase 7 GDExtension: hand the main window's handle to a
	# PowerShell helper that sets the "tool window" style. Must NOT wait for it:
	# the helper's hide/show calls need Godot to keep answering window messages,
	# so waiting here deadlocks (found in the Phase 0 spike).
	if OS.get_name() != "Windows":
		return
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,
		get_window().get_window_id())
	var ps1 := ProjectSettings.globalize_path("res://main/set_tool_window.ps1")
	toolwin_proc = OS.execute_with_pipe("powershell.exe", ["-NoProfile", "-ExecutionPolicy",
		"Bypass", "-File", ps1, "-Hwnd", str(hwnd)], false)


func _poll_tool_window_helper() -> void:
	if toolwin_proc.is_empty() or OS.is_process_running(toolwin_proc.pid):
		return
	# Only stdout: reading the already-closed stderr pipe prints a harmless engine error.
	var out: String = toolwin_proc.stdio.get_as_text()
	print("Taskbar button hidden (exit %d). %s" % [OS.get_process_exit_code(toolwin_proc.pid),
		out.strip_edges()])
	toolwin_proc = {}
