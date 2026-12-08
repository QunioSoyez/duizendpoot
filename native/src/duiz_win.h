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
	// True if this is the only running copy (holds a named mutex until the app quits).
	bool claim_single_instance(const String &name);
	// Global hotkey (Win32 MOD_* flags, virtual-key code). False if another app owns it.
	bool register_hotkey(int64_t mods, int64_t vk);
	void unregister_hotkey();
	// Hotkey presses since the last call (call once per frame).
	int64_t take_hotkey_presses();
	// True if another app's window covers the whole primary monitor (not maximized).
	bool other_app_fullscreen();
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
