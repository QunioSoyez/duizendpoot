extends GutTest
## Hide hotkey text -> Win32 MOD_* flags + virtual-key code (design §9 Round 8 P4),
## and the Start with Windows command (P7).


func test_default_hotkey() -> void:
	assert_eq(Hotkey.parse("Ctrl+Alt+D"), { "mods": Hotkey.MOD_CONTROL | Hotkey.MOD_ALT, "vk": 0x44 })


func test_case_spaces_and_other_keys() -> void:
	assert_eq(Hotkey.parse("  control + SHIFT + f12 "), { "mods": 0x2 | 0x4, "vk": 0x7B })
	assert_eq(Hotkey.parse("Win+Space"), { "mods": 0x8, "vk": 0x20 })
	assert_eq(Hotkey.parse("alt+5"), { "mods": 0x1, "vk": 0x35 })
	assert_eq(Hotkey.parse("Ctrl+Alt+F"), { "mods": 0x3, "vk": 0x46 })  # F the letter, not a function key
	assert_eq(Hotkey.parse("Ctrl+PageDown"), { "mods": 0x2, "vk": 0x22 })


func test_bad_text_gives_nothing() -> void:
	for text: String in ["", "D", "Shift+D", "Ctrl+Alt", "Ctrl+D+E", "Ctrl+Foo", "Ctrl++D",
			"Ctrl+Alt+", "Ctrl+F25", "Ctrl+F0", "Ctrl+Ctrl+D", "Ctrl+Alt+%"]:
		assert_eq(Hotkey.parse(text), {}, text)


func test_run_command_is_quoted_with_backslashes() -> void:
	assert_eq(Settings.run_command("C:/Users/Me/AppData/Local/Programs/Duizendpoot/Duizendpoot.exe"),
		"\"C:\\Users\\Me\\AppData\\Local\\Programs\\Duizendpoot\\Duizendpoot.exe\"")
