extends Node
## App entry point. Sets up the tray icon and hides Godot's main window
## (shrunk to 1x1, click-through, "tool window" style so it has no taskbar
## button or Alt+Tab entry; design §4). The pet lives in its own child window.
## Run from the repo root:
##   C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --path .

const TUNING_PATH := "res://tuning.cfg"
const TRAY_ICON := "res://spike/tray_icon.png"  # until the real app icon (Phase 7)

enum Menu { TOGGLE_PET, CHASE, ADD_SEGMENT, REMOVE_SEGMENT, QUIT }

var pet: Pet
var tray: StatusIndicator
var tray_menu: PopupMenu
var toolwin_proc := {}  # PowerShell helper (stdio, stderr, pid) while it runs


func _ready() -> void:
	var tuning := ConfigFile.new()
	var err := tuning.load(TUNING_PATH)
	if err != OK:
		push_warning("Couldn't read %s (error %d); using built-in defaults." % [TUNING_PATH, err])
	Engine.max_fps = int(tuning.get_value("window", "max_fps", 60))

	pet = Pet.new()
	pet.tuning = tuning
	add_child(pet)
	_make_tray()
	pet.chase_changed.connect(_on_chase_changed)
	_tuck_root_window.call_deferred()


func _process(_delta: float) -> void:
	_poll_tool_window_helper()


# ---------------------------------------------------------------- tray

func _make_tray() -> void:
	tray_menu = PopupMenu.new()
	tray_menu.add_item("Hide pet", Menu.TOGGLE_PET)
	tray_menu.add_check_item("Chase mouse", Menu.CHASE)
	tray_menu.set_item_checked(tray_menu.get_item_index(Menu.CHASE), pet.chase_on)
	if OS.is_debug_build():
		# Dev-only until the Phase 3 debug panel.
		tray_menu.add_separator("Debug")
		tray_menu.add_item("+ segment", Menu.ADD_SEGMENT)
		tray_menu.add_item("- segment", Menu.REMOVE_SEGMENT)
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
			pet.visible = not pet.visible
			tray_menu.set_item_text(tray_menu.get_item_index(Menu.TOGGLE_PET),
				"Hide pet" if pet.visible else "Show pet")
		Menu.CHASE:
			pet.set_chase(not pet.chase_on)
		Menu.ADD_SEGMENT:
			pet.set_grown(pet.get_grown() + 1)
		Menu.REMOVE_SEGMENT:
			pet.set_grown(pet.get_grown() - 1)
		Menu.QUIT:
			get_tree().quit()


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
