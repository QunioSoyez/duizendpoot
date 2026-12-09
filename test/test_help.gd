extends GutTest
## Help pages and the first-start hello (Phase 7 step 6, design §9 Round 8 P9).

const INFO := {"name": "Pootje", "hotkey": "Ctrl+Alt+D", "grace_days": 3, "low": 25}


func _all_text(pages: Array) -> String:
	var t := ""
	for pg: Dictionary in pages:
		for line: Array in pg["lines"]:
			t += str(line[1]) + "\n"
	return t


func test_five_pages_with_titles_and_lines() -> void:
	var pages := HelpText.pages(INFO)
	assert_eq(pages.size(), 5)
	for i in pages.size():
		assert_eq(pages[i]["title"], HelpText.PAGES[i])
		assert_gt(pages[i]["lines"].size(), 2, "page %s has lines" % HelpText.PAGES[i])


func test_hotkey_and_name_come_from_info() -> void:
	var tips := _all_text([HelpText.pages(INFO)[4]])
	assert_string_contains(tips, "Press Ctrl+Alt+D anywhere")
	assert_string_contains(_all_text(HelpText.pages(INFO)), "Pootje")
	assert_false(_all_text(HelpText.pages(INFO)).contains("Duizendpoot"),
		"the default name never shows when the pet has another name")
	var other := INFO.duplicate()
	other["hotkey"] = "Ctrl+Shift+F9"
	assert_string_contains(_all_text(HelpText.pages(other)), "Press Ctrl+Shift+F9 anywhere")


func test_no_hotkey_says_use_the_tray() -> void:
	var none := INFO.duplicate()
	none["hotkey"] = ""
	var t := _all_text(HelpText.pages(none))
	assert_false(t.contains("Press  anywhere"))
	assert_string_contains(t, "Use the tray icon instead")


func test_tuning_numbers_show() -> void:
	var odd := INFO.duplicate()
	odd["grace_days"] = 5
	odd["low"] = 30
	var t := _all_text(HelpText.pages(odd))
	assert_string_contains(t, "more than 5 days")
	assert_string_contains(t, "drops to 30 or below")


func test_every_icon_exists() -> void:
	for pg: Dictionary in HelpText.pages(INFO):
		for line: Array in pg["lines"]:
			var path := str(line[0])
			if path != "":
				assert_true(ResourceLoader.exists(path), "icon %s" % path)


func test_hello_banner_text() -> void:
	var h := HelpText.hello("Pootje")
	assert_eq(h[0], "Hi! I'm Pootje.")
	assert_eq(h[1], "Right-click my tray icon for Help.")


func test_help_window_fits_tallest_page() -> void:
	var w := HelpWindow.new()
	add_child_autofree(w)
	w.info = INFO
	w.toggle(Rect2i(0, 0, 1920, 1040))
	assert_true(w.visible)
	var first := w.size
	assert_gt(first.x, 300)
	assert_gt(first.y, 200)
	for i in HelpText.PAGES.size():
		w._show_page(i)
		assert_eq(w.page(), i)
		var need := Vector2i(w._panel.get_combined_minimum_size().ceil())
		assert_true(need.x <= first.x and need.y <= first.y,
			"page %d fits without resizing (%s vs %s)" % [i, need, first])
	w.toggle(Rect2i(0, 0, 1920, 1040))
	assert_false(w.visible, "tray Help again closes it")
