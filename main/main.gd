extends Node
## App entry point. Loads the game state (save + time away), creates the pet,
## the log home with the care toolbar, the meters panel and (dev builds) the debug panel, sets up the tray icon
## (menu order: design §4 / §9 Round 8; app settings in settings.cfg, game\settings.gd), and hides Godot's main window
## (no clickable area, "tool window" style so it has no taskbar button or
## Alt+Tab entry; design §4). Windows-only calls go through the DuizWin
## GDExtension (bin\, source in native\): tool window, single instance, the Ctrl+Alt+D hide
## hotkey, hiding while another app is full-screen, Start with Windows. Without it the
## app still runs, minus those features. The pet lives in its own child window.
## Tray Help opens the owner guide (ui\help_window.gd, text in ui\help_text.gd); on
## first start a "Hi! I'm *Name*..." banner points there (settings first_run_done).
## Run from the repo root:
##   C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --path .

const TUNING_PATH := "res://tuning.cfg"
const TRAY_ICON := "res://art/ui/tray_icon.png"  # form 0 head, made by tools\art\make_icons.py

enum Menu { TOGGLE_PET, METERS, CHASE, DEBUG, QUIT, HOME_DEV, RENAME, SOUND, AUTOSTART, HELP,
	SIZE_2, SIZE_3 }
const SIZE_IDS := { 2: Menu.SIZE_2, 3: Menu.SIZE_3 }

var state: GameState
var settings: Settings
var pet: Pet
var home: Home
var toolbar: CareToolbar
var care_flow: CareFlow
var growth_flow: GrowthFlow
var sound: Sound
var rename_window: RenameWindow
var help_window: HelpWindow
var _placed_area := Rect2i()  # work area the home was last placed in
var meters_panel: MetersPanel
var debug_panel: DebugPanel
var tray: StatusIndicator
var tray_menu: PopupMenu
var size_menu: PopupMenu
var _want_px := 0  # tray Pet size waiting to be applied (see _apply_pet_size)
var win: RefCounted  # DuizWin GDExtension (Windows helpers); null if the DLL isn't there
const RUN_NAME := "Duizendpoot"  # HKCU Run value name (Start with Windows)
# Hidden = hidden by the user (tray, hotkey) OR another app is full-screen. The two are
# kept apart so the full-screen check never shows a pet the user hid.
var _user_hidden := false
var _fullscreen_hidden := false
var _fullscreen_every := 1.0  # tuning [fullscreen] check_seconds
var _fullscreen_t := 0.0
var _last_fg_info := ""  # dev runs: what the full-screen check last saw (printed when it changes)
var _hotkey_text := ""  # the hide hotkey as Help shows it ("" = not registered)
var _hello_t := -1.0  # seconds until the first-start hello banner (< 0 = none waiting)
var _hello_seconds := 8.0  # tuning [help]
var _grace_days := 3  # for Help: tuning [neglect] grace_hours / 24
var _low_meter := 25  # for Help: tuning [emotes] low


func _ready() -> void:
	if ClassDB.class_exists("DuizWin"):
		win = ClassDB.instantiate("DuizWin")
		# Only one copy may run (Start with Windows + a manual start would fight over the save).
		if not win.claim_single_instance("Duizendpoot.SingleInstance"):
			print("Duizendpoot is already running; this copy quits.")
			set_process(false)
			get_tree().quit()
			return
	else:
		print("DuizWin extension not loaded: no taskbar hiding, hotkey, full-screen hiding or autostart.")
	var tuning := ConfigFile.new()
	var err := tuning.load(TUNING_PATH)
	if err != OK:
		push_warning("Couldn't read %s (error %d); using built-in defaults." % [TUNING_PATH, err])
	Engine.max_fps = int(tuning.get_value("window", "max_fps", 60))

	state = GameState.new()
	state.name = "GameState"
	state.setup(tuning)
	add_child(state)

	settings = Settings.new()
	settings.load_file()
	var px := settings.scale_or(int(tuning.get_value("pet", "scale", 2)))
	var item_scale := maxi(1, int(tuning.get_value("pet", "item_scale", 1)))
	home = Home.new()
	home.scale_px = px
	home.margin = Vector2i(int(tuning.get_value("home", "margin_x", 8)),
		int(tuning.get_value("home", "margin_y", 0)))
	home.blink_every = float(tuning.get_value("home", "blink_every", 5.0))
	home.blink_seconds = float(tuning.get_value("home", "blink_seconds", 0.15))
	add_child(home)
	toolbar = CareToolbar.new()
	toolbar.state = state
	toolbar.icon_px = 32 * item_scale  # toolbar keeps its size at any pet size (Round 8 P2)
	toolbar.gap = int(tuning.get_value("toolbar", "gap", 4))
	add_child(toolbar)
	# The pet window is created AFTER the log and toolbar so Windows stacks it on top
	# of them: it crawls into the hole in front of the log, not behind it. (Turning
	# always_on_top off and on to re-stack it froze the pet window's drawing.)
	pet = Pet.new()
	pet.tuning = tuning
	pet.start_form = state.form()
	pet.start_grown = state.segments()
	pet.start_scale = px
	if not state.pending_neglect.is_empty():
		# Lost segments while away: start at the old length so the sad event can shrink it.
		pet.start_form = int(state.pending_neglect["from_form"])
		pet.start_grown = int(state.pending_neglect["from_segments"])
	add_child(pet)
	pet.chase_on = settings.chase_on  # (the tray switch is remembered; tuning [chase] is only the first default)
	state.xp_changed.connect(func(_xp: int) -> void: pet.set_body(state.form(), state.segments()))
	_place_home()
	sound = Sound.new()
	sound.tuning = tuning
	sound.on = settings.sound_on
	add_child(sound)
	care_flow = CareFlow.new()
	care_flow.sound = sound
	care_flow.state = state
	care_flow.pet = pet
	care_flow.toolbar = toolbar
	care_flow.home = home
	care_flow.tuning = tuning
	care_flow.item_scale = item_scale
	add_child(care_flow)
	home.clicked.connect(care_flow.on_log_clicked)
	growth_flow = GrowthFlow.new()
	growth_flow.state = state
	growth_flow.pet = pet
	growth_flow.home = home
	growth_flow.care_flow = care_flow
	growth_flow.toolbar = toolbar
	growth_flow.tuning = tuning
	growth_flow.sound = sound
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

	help_window = HelpWindow.new()
	add_child(help_window)
	_hello_seconds = float(tuning.get_value("help", "hello_seconds", _hello_seconds))
	_grace_days = roundi(float(tuning.get_value("neglect", "grace_hours", 72.0)) / 24.0)
	_low_meter = roundi(float(tuning.get_value("emotes", "low", 25.0)))
	if not settings.first_run_done:
		_hello_t = maxf(0.0, float(tuning.get_value("help", "hello_delay", 2.0)))

	if OS.is_debug_build():
		debug_panel = DebugPanel.new()
		debug_panel.state = state
		debug_panel.play_evolution.connect(func() -> void: growth_flow.play_evolution())
		debug_panel.say_hello.connect(func() -> void: _hello_t = 0.0)
		debug_panel.visible = false
		add_child(debug_panel)

	_make_tray()
	pet.chase_changed.connect(_on_chase_changed)
	_fullscreen_every = maxf(0.1, float(tuning.get_value("fullscreen", "check_seconds", 1.0)))
	_register_hotkey(str(tuning.get_value("hotkey", "keys", "Ctrl+Alt+D")))
	_tuck_root_window.call_deferred()


func _process(delta: float) -> void:
	if win != null:
		_windows_step(delta)
	if pet.roam_area() != _placed_area:
		_place_home()  # work area changed (display scale, taskbar)
	_apply_pet_size()
	_hello_step(delta)
	if meters_panel.visible:
		meters_panel.follow(pet.screen_rect(), pet.roam_area())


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
	_check(Menu.CHASE, pet.chase_on)
	tray_menu.add_separator()
	size_menu = PopupMenu.new()
	for px: int in SIZE_IDS:
		size_menu.add_radio_check_item("%d×" % px, SIZE_IDS[px])
	size_menu.id_pressed.connect(_on_menu)
	tray_menu.add_child(size_menu)  # a submenu must be a child of its menu
	tray_menu.add_submenu_node_item("Pet size", size_menu)
	_show_size_checks(pet.pet_scale())
	tray_menu.add_check_item("Sound", Menu.SOUND)
	_check(Menu.SOUND, settings.sound_on)
	tray_menu.add_check_item("Start with Windows", Menu.AUTOSTART)
	_check(Menu.AUTOSTART, win != null and win.get_run_value(RUN_NAME) != "")
	tray_menu.set_item_disabled(tray_menu.get_item_index(Menu.AUTOSTART), not _autostart_allowed())
	tray_menu.add_separator()
	tray_menu.add_item("Help", Menu.HELP)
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
	tray.icon = load(TRAY_ICON)  # the imported texture (the PNG itself isn't in an exported build)
	add_child(tray)
	tray.menu = tray.get_path_to(tray_menu)
	tray.pressed.connect(_on_tray_pressed)


func _check(id: int, on: bool) -> void:
	tray_menu.set_item_checked(tray_menu.get_item_index(id), on)


func _show_size_checks(px: int) -> void:
	for p: int in SIZE_IDS:
		size_menu.set_item_checked(size_menu.get_item_index(SIZE_IDS[p]), p == px)


## Left-click on the tray icon = Show/Hide pet (right-click opens the menu).
func _on_tray_pressed(button: int, _at: Vector2i) -> void:
	if button == MOUSE_BUTTON_LEFT:
		_set_pet_shown(_user_hidden)


func _on_menu(id: int) -> void:
	match id:
		Menu.TOGGLE_PET:
			_set_pet_shown(_user_hidden)
		Menu.METERS:
			_toggle_meters()
		Menu.RENAME:
			rename_window.open(pet.roam_area())
		Menu.CHASE:
			pet.set_chase(not pet.chase_on)
		Menu.SIZE_2, Menu.SIZE_3:
			var px: int = SIZE_IDS.find_key(id)
			_show_size_checks(px)
			settings.pet_scale = px
			settings.save_file()
			_want_px = px
			_apply_pet_size()
		Menu.SOUND:
			settings.sound_on = not settings.sound_on
			settings.save_file()
			_check(Menu.SOUND, settings.sound_on)
			sound.on = settings.sound_on
			if sound.on:
				sound.play_now("chirp")  # so you hear it's on
			print("Sound: ", settings.sound_on)
		Menu.AUTOSTART:
			_toggle_autostart()
		Menu.HELP:
			_toggle_help()
		Menu.DEBUG:
			var area := pet.roam_area()
			debug_panel.position = area.position + (area.size - debug_panel.size) / 2
			debug_panel.show()
		Menu.HOME_DEV:
			_dev_home()
		Menu.QUIT:
			state.save_now()
			get_tree().quit()


## Tray Hide/Show, tray left-click and the hotkey: the user's own hide. The pet
## keeps living while hidden. Ignored while the evolution screen is up.
func _set_pet_shown(on: bool) -> void:
	if growth_flow.is_evolving():
		return
	_user_hidden = not on
	tray_menu.set_item_text(tray_menu.get_item_index(Menu.TOGGLE_PET),
		"Hide pet" if on else "Show pet")
	_refresh_shown()


## Shows the pet, log and toolbar unless the user hid them or another app is
## full-screen. Hiding puts anything out on the desktop away and closes the meters;
## nothing else stops. Left alone while the evolution screen is up (it hides and
## shows them itself; the next full-screen check catches up afterwards).
func _refresh_shown() -> void:
	var on := not _user_hidden and not _fullscreen_hidden
	sound.hidden = not on  # silent while hidden (also during an evolution)
	if growth_flow.is_evolving() or on == pet.visible:
		return
	if not on:
		meters_panel.visible = false
		help_window.close()  # (screen sharing: nothing of ours left on screen)
		care_flow.put_away_items("put away, pet hidden")
	home.visible = on
	toolbar.visible = on
	pet.visible = on  # shown last so it stacks on top of the log and toolbar


# ---------------------------------------------------------------- DuizWin (Windows only)

## Hide hotkey (design §9 Round 8 P4). If the text is bad or another app owns the
## key, a warning is printed and the tray still works.
func _register_hotkey(keys: String) -> void:
	if win == null:
		return
	var hk := Hotkey.parse(keys)
	if hk.is_empty():
		push_warning("Hide hotkey \"%s\" not understood (tuning [hotkey] keys); no hotkey." % keys)
	elif win.register_hotkey(int(hk["mods"]), int(hk["vk"])):
		_hotkey_text = keys
		print("Hide hotkey: ", keys)
	else:
		push_warning("Hide hotkey %s is taken by another app; use the tray icon to hide the pet." % keys)


## Every frame: hotkey presses; every [fullscreen] check_seconds: is another app full-screen?
func _windows_step(delta: float) -> void:
	if win.take_hotkey_presses() > 0:
		_set_pet_shown(_user_hidden)
	_fullscreen_t -= delta
	if _fullscreen_t <= 0.0:
		_fullscreen_t = _fullscreen_every
		var full: bool = win.other_app_fullscreen()
		if OS.is_debug_build() and win.has_method("foreground_info"):
			var info: String = win.foreground_info()
			if info != _last_fg_info:
				_last_fg_info = info
				print("Full-screen check sees: %s -> %s" % [info, "full-screen" if full else "not full-screen"])
		if full != _fullscreen_hidden:
			_fullscreen_hidden = full
			print("Another app went full-screen" if full else "Full-screen app gone")
		_refresh_shown()  # every check, so it also catches up after the evolution screen


## Start with Windows only from the exported release exe (design §9 Round 8 P7):
## a dev run would point Windows at Godot's editor exe.
func _autostart_allowed() -> bool:
	return win != null and not OS.has_feature("editor") and not OS.is_debug_build()


func _toggle_autostart() -> void:
	if not _autostart_allowed():
		return
	var on := not tray_menu.is_item_checked(tray_menu.get_item_index(Menu.AUTOSTART))
	var cmd := Settings.run_command(OS.get_executable_path()) if on else ""
	if win.set_run_value(RUN_NAME, cmd):
		_check(Menu.AUTOSTART, on)
		print("Start with Windows: ", on)
	else:
		push_warning("Couldn't change Start with Windows (registry).")


## Tray Pet size (design §9 Round 8 P2): the pet and the log change size in
## place (same windows, so the stacking order stays; the toolbar, items and
## bubbles keep their size). Waits while the evolution screen is up or the pet
## is walking/crawling in or out of the log (its path is set from the old hole);
## asleep or hiding inside the log is fine.
func _apply_pet_size() -> void:
	if _want_px == 0:
		return
	if growth_flow.is_evolving() or (pet.in_home() and not pet.is_inside()):
		return
	var px := _want_px
	_want_px = 0
	home.set_scale_px(px)
	pet.set_scale(px)
	_place_home()
	print("Pet size: %d×" % px)


# ---------------------------------------------------------------- Help (Phase 7 step 6)

## Tray Help: opens the Help window in the middle of the work area, or closes it.
## Ignored while the evolution screen is up (it would pop up over it).
func _toggle_help() -> void:
	if growth_flow.is_evolving():
		return
	help_window.info = {"name": state.pet_name, "hotkey": _hotkey_text,
		"grace_days": _grace_days, "low": _low_meter}
	help_window.toggle(pet.roam_area())


## First start (design §9 Round 8 P9): "Hi! I'm *Name*. Right-click my tray icon for
## Help." over the pet, hello_delay s after start, or as soon as it can be seen (not
## hidden, not in the log, nothing else playing). Shown once (settings first_run_done).
func _hello_step(delta: float) -> void:
	if _hello_t < 0.0:
		return
	_hello_t -= delta
	if _hello_t > 0.0 or not growth_flow.can_greet():
		return
	_hello_t = -1.0
	var words := HelpText.hello(state.pet_name)
	growth_flow.show_banner(words[0], words[1], _hello_seconds)
	if not settings.first_run_done:
		settings.first_run_done = true
		settings.save_file()
	print("Hello banner shown")


## Dev (Phase 5 step 4): hide in the log now, or come out if hiding.
func _dev_home() -> void:
	meters_panel.visible = false
	care_flow.dev_hide()


func _on_pet_entered_home() -> void:
	meters_panel.visible = false
	home.set_occupied(true)


func _on_chase_changed(on: bool) -> void:
	_check(Menu.CHASE, on)
	settings.chase_on = on
	settings.save_file()


# ---------------------------------------------------------------- main window

func _tuck_root_window() -> void:
	var root := get_window()
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	root.size = Vector2i(1, 1)  # Godot keeps its main window at 64x64 or more
	root.position = area.position
	_make_unclickable(root)
	_apply_tool_window_style()


## The main window is always there, on top, in the corner of the work area: it must
## never take a click (it blocked the Recycle Bin, Dec 20). See Pet.NO_CLICK_SHAPE.
func _make_unclickable(w: Window) -> void:
	w.mouse_passthrough = true
	w.mouse_passthrough_polygon = Pet.NO_CLICK_SHAPE


## "Tool window" style on Godot's main window: no taskbar button or Alt+Tab entry
## (design §4). Done by the DuizWin extension (replaced the Phase 0 PowerShell helper).
func _apply_tool_window_style() -> void:
	if win == null:
		return
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,
		get_window().get_window_id())
	print("Taskbar button hidden: ", win.set_tool_window(hwnd))
