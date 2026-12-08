class_name Hotkey
extends RefCounted
## The global hide/show hotkey text from tuning [hotkey] keys (e.g. "Ctrl+Alt+D",
## design §9 Round 8 P4) turned into what Windows' RegisterHotKey wants: MOD_* flags
## and a virtual-key code (DuizWin.register_hotkey). Pure, so GUT can test it.
## Accepts Ctrl/Control, Alt, Shift, Win plus one key: A-Z, 0-9, F1-F24, Space,
## Home, End, Insert, Delete, PageUp, PageDown, Up, Down, Left, Right, Pause.
## Case and spaces don't matter. Needs Ctrl, Alt or Win (a bare key or Shift+key
## would be taken away from every other app).

const MOD_ALT := 0x1
const MOD_CONTROL := 0x2
const MOD_SHIFT := 0x4
const MOD_WIN := 0x8

const MODS := { "ctrl": MOD_CONTROL, "control": MOD_CONTROL, "alt": MOD_ALT,
	"shift": MOD_SHIFT, "win": MOD_WIN, "windows": MOD_WIN }
const NAMED_KEYS := { "space": 0x20, "pageup": 0x21, "pagedown": 0x22, "end": 0x23,
	"home": 0x24, "left": 0x25, "up": 0x26, "right": 0x27, "down": 0x28,
	"insert": 0x2D, "delete": 0x2E, "pause": 0x13 }


## { "mods": int, "vk": int }, or {} if the text isn't a usable hotkey.
static func parse(text: String) -> Dictionary:
	var mods := 0
	var vk := 0
	for raw: String in text.split("+"):
		var part := raw.strip_edges().to_lower()
		if part.is_empty():
			return {}  # "", "Ctrl++D", a trailing +
		if MODS.has(part):
			var m := int(MODS[part])
			if mods & m:
				return {}  # the same modifier twice
			mods |= m
		elif vk != 0:
			return {}  # two keys
		else:
			vk = key_code(part)
			if vk == 0:
				return {}
	if vk == 0 or (mods & ~MOD_SHIFT) == 0:
		return {}
	return { "mods": mods, "vk": vk }


## Windows virtual-key code for one key name (lower case), 0 if unknown.
static func key_code(key: String) -> int:
	if key.length() == 1:
		var c := key.to_upper().unicode_at(0)
		if (c >= 0x41 and c <= 0x5A) or (c >= 0x30 and c <= 0x39):
			return c  # VK codes for A-Z and 0-9 are their capital ASCII codes
		return 0
	if key.begins_with("f") and key.substr(1).is_valid_int():
		var n := key.substr(1).to_int()
		return 0x6F + n if n >= 1 and n <= 24 else 0  # VK_F1 = 0x70
	return int(NAMED_KEYS.get(key, 0))
