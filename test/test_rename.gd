extends GutTest
## Pet name rules (design §9 Round 6): max 16 characters, spaces trimmed, blank keeps the old name.


func test_trims_spaces() -> void:
	assert_eq(GameState.clean_name("  Pootje  ", "Old"), "Pootje")


func test_blank_keeps_old_name() -> void:
	assert_eq(GameState.clean_name("", "Old"), "Old")
	assert_eq(GameState.clean_name("    ", "Old"), "Old")


func test_max_16_characters() -> void:
	assert_eq(GameState.clean_name("Abcdefghijklmnopqrstu", "Old"), "Abcdefghijklmnop")
	assert_eq(GameState.clean_name("Abcdefghijklmno  xyz", "Old"), "Abcdefghijklmno")  # no trailing space
