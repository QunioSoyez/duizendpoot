#pragma once
// DuizWin: the few Windows calls Duizendpoot needs that Godot can't do (design §4, §9 Round 8 P6).
// GDScript makes one with ClassDB.instantiate("DuizWin") only if the class exists, so the app
// still runs (with these features off) when the DLL is missing, e.g. on Linux for tests.

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {

class DuizWin : public RefCounted {
	GDCLASS(DuizWin, RefCounted)

protected:
	static void _bind_methods();

public:
	DuizWin();
	~DuizWin();

	// "Tool window" style on a window: no taskbar button, no Alt+Tab entry.
	bool set_tool_window(int64_t hwnd);
	// Lets every click through a window to whatever is under it, other apps and the desktop
	// included, without clipping what it draws. Call again each time the window is shown
	// (Godot makes a new one).
	bool set_click_through(int64_t hwnd);
	// True if this is the only running copy (holds a named mutex until the app quits).
	bool claim_single_instance(const String &name);
	// Global hotkey (Win32 MOD_* flags, virtual-key code). False if another app owns it.
	bool register_hotkey(int64_t mods, int64_t vk);
	void unregister_hotkey();
	// Hotkey presses since the last call (call once per frame).
	int64_t take_hotkey_presses();
	// True if another app's window covers the whole primary monitor (a maximized window
	// counts only if it fits the monitor exactly: Chrome F11 keeps the maximized flag).
	bool other_app_fullscreen();
	// Debug: what other_app_fullscreen() sees (foreground window class, ours?, flags, rects).
	String foreground_info();
	// HKCU ...\CurrentVersion\Run value (Start with Windows). "" = not set.
	String get_run_value(const String &name);
	// Sets it; an empty command removes it.
	bool set_run_value(const String &name, const String &command);

private:
	void *mutex = nullptr;
	void *msg_window = nullptr;
	bool hotkey_on = false;
};

} // namespace godot
