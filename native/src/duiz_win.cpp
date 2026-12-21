#include "duiz_win.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <atomic>
#include <cstdio>
#include <cwchar>
#include <string>
#endif

using namespace godot;

#ifdef _WIN32
namespace {

const int HOTKEY_ID = 1;
const wchar_t *MSG_CLASS = L"DuizendpootHotkeyWindow";
const wchar_t *RUN_KEY = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
std::atomic<int> g_presses{ 0 };

// Godot's message loop dispatches every message of the main thread, so WM_HOTKEY sent
// to our hidden message-only window arrives here.
LRESULT CALLBACK hotkey_proc(HWND hwnd, UINT msg, WPARAM wparam, LPARAM lparam) {
	if (msg == WM_HOTKEY && wparam == HOTKEY_ID) {
		g_presses++;
		return 0;
	}
	return DefWindowProcW(hwnd, msg, wparam, lparam);
}

// Godot String -> UTF-16 (wchar_t is 16-bit on Windows).
std::wstring wide(const String &s) {
	Char16String u = s.utf16();
	return std::wstring(reinterpret_cast<const wchar_t *>(u.get_data()));
}

} // namespace
#endif

void DuizWin::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_tool_window", "hwnd"), &DuizWin::set_tool_window);
	ClassDB::bind_method(D_METHOD("set_click_through", "hwnd"), &DuizWin::set_click_through);
	ClassDB::bind_method(D_METHOD("claim_single_instance", "name"), &DuizWin::claim_single_instance);
	ClassDB::bind_method(D_METHOD("register_hotkey", "mods", "vk"), &DuizWin::register_hotkey);
	ClassDB::bind_method(D_METHOD("unregister_hotkey"), &DuizWin::unregister_hotkey);
	ClassDB::bind_method(D_METHOD("take_hotkey_presses"), &DuizWin::take_hotkey_presses);
	ClassDB::bind_method(D_METHOD("other_app_fullscreen"), &DuizWin::other_app_fullscreen);
	ClassDB::bind_method(D_METHOD("foreground_info"), &DuizWin::foreground_info);
	ClassDB::bind_method(D_METHOD("get_run_value", "name"), &DuizWin::get_run_value);
	ClassDB::bind_method(D_METHOD("set_run_value", "name", "command"), &DuizWin::set_run_value);
}

DuizWin::DuizWin() {}

DuizWin::~DuizWin() {
	unregister_hotkey();
#ifdef _WIN32
	if (msg_window) {
		DestroyWindow(static_cast<HWND>(msg_window));
		msg_window = nullptr;
	}
	if (mutex) {
		CloseHandle(static_cast<HANDLE>(mutex));
		mutex = nullptr;
	}
#endif
}

bool DuizWin::set_tool_window(int64_t hwnd) {
#ifdef _WIN32
	HWND h = reinterpret_cast<HWND>(static_cast<intptr_t>(hwnd));
	if (!IsWindow(h)) {
		return false;
	}
	LONG_PTR before = GetWindowLongPtrW(h, GWL_EXSTYLE);
	// The taskbar only re-checks the style when a window is shown: hide -> change -> show.
	ShowWindow(h, SW_HIDE);
	SetWindowLongPtrW(h, GWL_EXSTYLE, (before | WS_EX_TOOLWINDOW) & ~static_cast<LONG_PTR>(WS_EX_APPWINDOW));
	ShowWindow(h, SW_SHOWNOACTIVATE);
	LONG_PTR after = GetWindowLongPtrW(h, GWL_EXSTYLE);
	return (after & WS_EX_TOOLWINDOW) != 0;
#else
	return false;
#endif
}

bool DuizWin::set_click_through(int64_t hwnd) {
#ifdef _WIN32
	HWND h = reinterpret_cast<HWND>(static_cast<intptr_t>(hwnd));
	if (!IsWindow(h)) {
		return false;
	}
	// Both styles are needed: WS_EX_TRANSPARENT alone doesn't pass clicks to other apps.
	const LONG_PTR want = WS_EX_LAYERED | WS_EX_TRANSPARENT;
	SetWindowLongPtrW(h, GWL_EXSTYLE, GetWindowLongPtrW(h, GWL_EXSTYLE) | want);
	// A layered window stays invisible until its opacity is set (255 = as drawn).
	if (!SetLayeredWindowAttributes(h, 0, 255, LWA_ALPHA)) {
		return false;
	}
	return (GetWindowLongPtrW(h, GWL_EXSTYLE) & want) == want;
#else
	return false;
#endif
}

bool DuizWin::claim_single_instance(const String &name) {
#ifdef _WIN32
	if (mutex) {
		return true;
	}
	std::wstring n = L"Local\\" + wide(name);
	HANDLE m = CreateMutexW(nullptr, FALSE, n.c_str());
	if (m == nullptr) {
		return true;  // couldn't check: don't block the app
	}
	if (GetLastError() == ERROR_ALREADY_EXISTS) {
		CloseHandle(m);
		return false;
	}
	mutex = m;
	return true;
#else
	return true;
#endif
}

bool DuizWin::register_hotkey(int64_t mods, int64_t vk) {
#ifdef _WIN32
	unregister_hotkey();
	if (!msg_window) {
		HINSTANCE inst = GetModuleHandleW(nullptr);
		WNDCLASSEXW wc = {};
		wc.cbSize = sizeof(wc);
		wc.lpfnWndProc = hotkey_proc;
		wc.hInstance = inst;
		wc.lpszClassName = MSG_CLASS;
		RegisterClassExW(&wc);  // fails harmlessly if already registered
		msg_window = CreateWindowExW(0, MSG_CLASS, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, inst, nullptr);
		if (!msg_window) {
			return false;
		}
	}
	hotkey_on = RegisterHotKey(static_cast<HWND>(msg_window), HOTKEY_ID,
						static_cast<UINT>(mods) | MOD_NOREPEAT, static_cast<UINT>(vk)) != 0;
	return hotkey_on;
#else
	return false;
#endif
}

void DuizWin::unregister_hotkey() {
#ifdef _WIN32
	if (hotkey_on && msg_window) {
		UnregisterHotKey(static_cast<HWND>(msg_window), HOTKEY_ID);
	}
#endif
	hotkey_on = false;
}

int64_t DuizWin::take_hotkey_presses() {
#ifdef _WIN32
	return g_presses.exchange(0);
#else
	return 0;
#endif
}

bool DuizWin::other_app_fullscreen() {
#ifdef _WIN32
	HWND fg = GetForegroundWindow();
	if (fg == nullptr || !IsWindowVisible(fg) || IsIconic(fg)) {
		return false;
	}
	DWORD pid = 0;
	GetWindowThreadProcessId(fg, &pid);
	if (pid == GetCurrentProcessId()) {
		return false;  // our own windows (the evolution screen is full-screen)
	}
	if (fg == GetShellWindow() || fg == GetDesktopWindow()) {
		return false;
	}
	wchar_t cls[64] = {};
	GetClassNameW(fg, cls, 64);
	if (wcscmp(cls, L"Progman") == 0 || wcscmp(cls, L"WorkerW") == 0) {
		return false;  // the desktop itself
	}
	POINT origin = { 0, 0 };  // the primary monitor always has (0, 0) at its top-left
	MONITORINFO mi = {};
	mi.cbSize = sizeof(mi);
	if (!GetMonitorInfoW(MonitorFromPoint(origin, MONITOR_DEFAULTTOPRIMARY), &mi)) {
		return false;
	}
	RECT r;
	if (!GetWindowRect(fg, &r)) {
		return false;
	}
	const RECT &m = mi.rcMonitor;
	if (r.left > m.left || r.top > m.top || r.right < m.right || r.bottom < m.bottom) {
		return false;  // doesn't cover the whole monitor
	}
	// Chrome (F11) and others keep the "maximized" flag while full-screen, so the flag
	// alone can't be trusted. A really maximized window hangs a few px off the edges
	// (its hidden borders); full-screen fits the monitor exactly. This also keeps a
	// maximized window from counting when the taskbar is set to auto-hide.
	if (IsZoomed(fg)) {
		return r.left == m.left && r.top == m.top && r.right == m.right && r.bottom == m.bottom;
	}
	return true;
#else
	return false;
#endif
}

String DuizWin::foreground_info() {
#ifdef _WIN32
	HWND fg = GetForegroundWindow();
	if (fg == nullptr) {
		return String("no foreground window");
	}
	DWORD pid = 0;
	GetWindowThreadProcessId(fg, &pid);
	wchar_t cls[64] = {};
	GetClassNameW(fg, cls, 64);
	RECT r = {};
	GetWindowRect(fg, &r);
	POINT origin = { 0, 0 };
	MONITORINFO mi = {};
	mi.cbSize = sizeof(mi);
	GetMonitorInfoW(MonitorFromPoint(origin, MONITOR_DEFAULTTOPRIMARY), &mi);
	wchar_t buf[400];
	swprintf(buf, 400,
			L"class=%ls ours=%d visible=%d minimized=%d maximized=%d window=(%ld,%ld)-(%ld,%ld) primary=(%ld,%ld)-(%ld,%ld) dpi=%u",
			cls, pid == GetCurrentProcessId() ? 1 : 0, IsWindowVisible(fg) ? 1 : 0, IsIconic(fg) ? 1 : 0,
			IsZoomed(fg) ? 1 : 0, r.left, r.top, r.right, r.bottom,
			mi.rcMonitor.left, mi.rcMonitor.top, mi.rcMonitor.right, mi.rcMonitor.bottom, GetDpiForWindow(fg));
	return String(buf);
#else
	return String();
#endif
}

String DuizWin::get_run_value(const String &name) {
#ifdef _WIN32
	HKEY key;
	if (RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, KEY_QUERY_VALUE, &key) != ERROR_SUCCESS) {
		return String();
	}
	std::wstring n = wide(name);
	DWORD type = 0;
	DWORD bytes = 0;
	String out;
	if (RegQueryValueExW(key, n.c_str(), nullptr, &type, nullptr, &bytes) == ERROR_SUCCESS && type == REG_SZ && bytes > 0) {
		std::wstring buf(bytes / sizeof(wchar_t) + 1, L'\0');
		if (RegQueryValueExW(key, n.c_str(), nullptr, &type, reinterpret_cast<LPBYTE>(&buf[0]), &bytes) == ERROR_SUCCESS) {
			out = String(buf.c_str());
		}
	}
	RegCloseKey(key);
	return out;
#else
	return String();
#endif
}

bool DuizWin::set_run_value(const String &name, const String &command) {
#ifdef _WIN32
	HKEY key;
	if (RegCreateKeyExW(HKEY_CURRENT_USER, RUN_KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS) {
		return false;
	}
	std::wstring n = wide(name);
	LONG res;
	if (command.is_empty()) {
		res = RegDeleteValueW(key, n.c_str());
		if (res == ERROR_FILE_NOT_FOUND) {
			res = ERROR_SUCCESS;
		}
	} else {
		std::wstring c = wide(command);
		res = RegSetValueExW(key, n.c_str(), 0, REG_SZ, reinterpret_cast<const BYTE *>(c.c_str()),
				static_cast<DWORD>((c.size() + 1) * sizeof(wchar_t)));
	}
	RegCloseKey(key);
	return res == ERROR_SUCCESS;
#else
	return false;
#endif
}
