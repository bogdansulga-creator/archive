## Endings collection tests: the counter label on the final epilogue page
## and the persistent collection file (the test copy lives in user://test_tmp/,
## so a test run never pollutes the player's real progress).
extends Node


const MAIN_SCENE_PATH: String = "res://main.tscn"
const TEST_DIR: String = "user://test_tmp"
const TEST_PATH: String = "user://test_tmp/endings_seen_test.cfg"


func _clear_test_file() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir != null and dir.file_exists("endings_seen_test.cfg"):
		dir.remove("endings_seen_test.cfg")


func _spawn_keeper() -> Control:
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	var keeper: Control = scene.instantiate()
	keeper.save_path = "user://test_tmp/savegame_endings_test.cfg"
	add_child(keeper)
	return keeper


## A fresh keeper with a clean test-only collection file, forced to Russian.
func _fresh_keeper() -> Control:
	_clear_test_file()
	var keeper: Control = _spawn_keeper()
	keeper.endings_seen_path = TEST_PATH
	keeper.current_language = "ru"
	keeper._apply_locale()
	return keeper


func _set_meters(keeper: Control, crown: int, church: int, archive: int) -> void:
	keeper.crown_trust = crown
	keeper.church_trust = church
	keeper.archive_integrity = archive
	keeper.forged_once = false
	keeper.forgery_revealed = false
	keeper.archive_destroyed = false
	keeper.story_flags = {"selda": "unknown", "igumen": "unknown", "captain": "unknown", "teo": "ok", "forgeries": 0, "first_sheet": "none"}


## The counter lives on the last epilogue sheet, wherever that is.
func _goto_last_page(keeper: Control) -> void:
	keeper.epilogue_page = keeper.epilogue_pages.size() - 1
	keeper._show_epilogue_page(false)


func _left_click() -> InputEventMouseButton:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	return click


func test_counter_appears_on_final_epilogue_page() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	assert(keeper.endings_seen_label.visible, "the counter must appear on the last epilogue page")
	assert(keeper.endings_names_label.visible, "the names line must appear on the last epilogue page")
	assert(keeper.endings_seen_label.text == "Исходов открыто: 1 из 8", "unexpected text: " + keeper.endings_seen_label.text)
	assert(keeper.endings_names_label.text == "Тишина", "unexpected names: " + keeper.endings_names_label.text)
	assert(FileAccess.file_exists(TEST_PATH), "the endings file must be created")
	keeper.queue_free()


func test_ending_is_recorded_once_and_persists() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	assert(keeper.endings_seen_ids().size() == 1, "the same ending must not be counted twice")
	keeper.archive_destroyed = true
	keeper.forged_once = true
	keeper._show_epilogue()
	_goto_last_page(keeper)
	assert(keeper.endings_seen_label.text == "Исходов открыто: 2 из 8", "unexpected text: " + keeper.endings_seen_label.text)
	assert(keeper.endings_names_label.text == "Подделки раскрыты · Тишина", "unexpected names: " + keeper.endings_names_label.text)
	keeper.queue_free()
	# a fresh keeper reads the same file and keeps the count
	var keeper2: Control = _spawn_keeper()
	keeper2.endings_seen_path = TEST_PATH
	_set_meters(keeper2, 50, 50, 50)
	keeper2._show_epilogue()
	_goto_last_page(keeper2)
	assert(keeper2.endings_seen_ids().size() == 2, "the collection must persist between runs")
	keeper2.queue_free()


func test_counter_hidden_on_other_screens() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	assert(keeper.endings_seen_label.visible, "baseline: the counter is visible")
	assert(keeper.endings_names_label.visible, "baseline: the names line is visible")
	keeper.week_index = 0
	keeper.document_index = 0
	keeper._show_document(false)
	assert(not keeper.endings_seen_label.visible, "the counter must hide on a document")
	assert(not keeper.endings_names_label.visible, "the names line must hide on a document")
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper.week_index = 0
	keeper._show_chronicle(false)
	assert(not keeper.endings_seen_label.visible, "the counter must hide on a chronicle")
	assert(not keeper.endings_names_label.visible, "the names line must hide on a chronicle")
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper._render_threshold_event(keeper.threshold_events[0], false)
	assert(not keeper.endings_seen_label.visible, "the counter must hide on a service paper")
	assert(not keeper.endings_names_label.visible, "the names line must hide on a service paper")
	keeper.queue_free()


func test_counter_is_english_after_switch() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper.current_language = "en"
	keeper._refresh_view()
	assert(keeper.endings_seen_label.visible, "the counter must survive the language switch")
	assert(keeper.endings_seen_label.text == "Endings seen: 1 of 8", "unexpected text: " + keeper.endings_seen_label.text)
	assert(keeper.endings_names_label.text == "Silence", "unexpected names: " + keeper.endings_names_label.text)
	assert(keeper.week_title.text != "Мирный год", "the week caption must switch language too")
	keeper.queue_free()


## The full eight-name collection must stay one line in both languages.
func test_full_collection_line_fits_one_line() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	for ending_id in keeper.ENDING_NAMES:
		keeper.mark_ending_seen(String(ending_id))
	var font: Font = ThemeDB.fallback_font
	for lang in ["ru", "en"]:
		keeper.current_language = lang
		keeper._show_epilogue()
		_goto_last_page(keeper)
		var text: String = keeper.endings_names_label.text
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		assert(width <= 1150.0, "%s collection line too wide: %.0f px «%s»" % [lang, width, text])
	keeper.queue_free()


## The counter line opens the collection inventory and "Назад" returns.
func test_inventory_opens_from_counter_and_lists_cells() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper._on_endings_seen_gui_input(_left_click())
	assert(keeper.endings_inventory_open, "the click must open the inventory")
	assert(keeper.inventory_grid.visible, "the grid must be visible")
	assert(not keeper.doc_text.visible, "the sheet text must give way to the grid")
	assert(keeper.doc_title.text == "Опись сборника", "unexpected title: " + keeper.doc_title.text)
	assert(keeper.continue_button.visible and keeper.continue_button.text == "Назад", "the back button must be offered")
	var texts: Array[String] = []
	for cell in keeper.inventory_grid.get_children():
		texts.append(String(cell.get("text")))
	assert(texts.count("Тишина") == 1, "the opened ending must be named: %s" % [texts])
	assert(texts.count("—") == 7, "seven cells must stay dashed: %s" % [texts])
	keeper._on_continue_pressed()
	assert(not keeper.endings_inventory_open, "back must close the inventory")
	assert(keeper.doc_text.visible and not keeper.inventory_grid.visible, "the epilogue sheet must return")
	assert(keeper.endings_seen_label.visible, "the counter must return")
	keeper.queue_free()


func test_inventory_is_english_after_switch() -> void:
	var keeper: Control = _fresh_keeper()
	_set_meters(keeper, 50, 50, 50)
	keeper._show_epilogue()
	_goto_last_page(keeper)
	keeper._on_endings_seen_gui_input(_left_click())
	assert(keeper.endings_inventory_open, "baseline: the inventory is open")
	keeper.current_language = "en"
	keeper._refresh_view()
	assert(keeper.endings_inventory_open, "the switch must keep the inventory open")
	assert(keeper.doc_title.text == "The Collection Inventory", "unexpected title: " + keeper.doc_title.text)
	var opened_names: int = 0
	for cell in keeper.inventory_grid.get_children():
		if String(cell.get("text")) == "Silence":
			opened_names += 1
	assert(opened_names == 1, "the opened ending must be named in english")
	keeper.queue_free()


## Runs last: leaves no test files behind.
func test_temp_files_are_cleaned() -> void:
	_clear_test_file()
	assert(not FileAccess.file_exists(TEST_PATH), "the temp collection file must be removed")
