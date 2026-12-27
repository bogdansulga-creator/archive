## Progress-saving tests.
##
## The save is written at clean screen boundaries (a freshly shown document,
## chronicle or epilogue page) into user://savegame.cfg — separate from the
## language/sound settings. These tests simulate a page reload by spawning a
## fresh keeper on the same scratch files. Nothing here touches the player's
## real save, settings or ending collection: every path is a scratch copy in
## user://test_tmp/.
extends Node


const MAIN_SCENE_PATH: String = "res://main.tscn"
const TEST_DIR: String = "user://test_tmp"
const TEST_SAVE: String = "user://test_tmp/savegame_test.cfg"
const TEST_SETTINGS: String = "user://test_tmp/settings_save_test.cfg"
const TEST_ENDINGS: String = "user://test_tmp/endings_seen_save_test.cfg"


func _clear_files() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for file_name in ["savegame_test.cfg", "settings_save_test.cfg", "endings_seen_save_test.cfg"]:
		if dir.file_exists(file_name):
			dir.remove(file_name)


func _spawn_keeper(p_clear: bool = true) -> Control:
	if p_clear:
		_clear_files()
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	var keeper: Control = scene.instantiate()
	keeper.save_path = TEST_SAVE
	keeper.settings_path = TEST_SETTINGS
	keeper.endings_seen_path = TEST_ENDINGS
	add_child(keeper)
	keeper.current_language = "ru"
	keeper._apply_locale()
	return keeper


## A page reload: the old keeper goes away, a fresh one reads the same files.
func _reload(keeper: Control) -> Control:
	keeper.queue_free()
	return _spawn_keeper(false)


## The first week-1 document and verdict that drops crown or church to zero,
## so a threshold paper is guaranteed to trigger.
func _find_crossing_choice(keeper: Control) -> Dictionary:
	for doc_index in (keeper.weeks[0]["documents"] as Array).size():
		var document: Dictionary = keeper.weeks[0]["documents"][doc_index]
		for verdict in ["save", "fake", "burn"]:
			var outcome: Dictionary = document["outcomes"][verdict]
			for meter in ["crown", "church"]:
				if int(outcome.get(meter, 0)) < 0:
					return {"doc": doc_index, "verdict": verdict, "meter": meter}
	return {}


func test_verdict_then_reload_keeps_state_and_next_document() -> void:
	var keeper: Control = _spawn_keeper()
	assert(keeper._start_mode == "new", "a cleared scratch file means a new run")
	keeper._on_start_pressed()
	assert(FileAccess.file_exists(TEST_SAVE), "the first document must be saved")
	var outcome: Dictionary = keeper.weeks[0]["documents"][0]["outcomes"]["fake"]
	var expected_crown: int = clampi(50 + int(outcome["crown"]), 0, 100)
	keeper._on_verdict_chosen("fake")
	keeper._on_continue_pressed()
	assert(keeper.document_index == 1, "baseline: the next document is on screen")
	var expected_flags: Dictionary = keeper.story_flags.duplicate(true)
	keeper.queue_free()
	var reloaded: Control = _spawn_keeper(false)
	assert(reloaded._start_mode == "resume", "the save must offer Continue, got: " + reloaded._start_mode)
	assert(reloaded.start_button.text == "Продолжить", "unexpected text: " + reloaded.start_button.text)
	assert(reloaded.start_over_button.visible, "the start-over option must be offered")
	assert(reloaded.start_hint.text == "Сохранена неделя 1 из 4", "unexpected hint: " + reloaded.start_hint.text)
	reloaded._on_start_pressed()
	assert(not reloaded.start_overlay.visible, "Continue must begin the run")
	assert(reloaded.week_index == 0 and reloaded.document_index == 1, "the next document must be restored")
	assert(reloaded.crown_trust == expected_crown, "the meters must survive the reload")
	assert(reloaded.story_flags == expected_flags, "the hidden flags must survive the reload")
	var expected_title: String = String(reloaded.weeks[0]["documents"][1]["title"])
	assert(reloaded.doc_title.text == expected_title, "unexpected title: " + reloaded.doc_title.text)
	reloaded.queue_free()


func test_threshold_paper_is_not_repeated_after_reload() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	var choice: Dictionary = _find_crossing_choice(keeper)
	assert(not choice.is_empty(), "the first week must offer a meter-dropping verdict")
	var doc_index: int = int(choice["doc"])
	var verdict: String = String(choice["verdict"])
	var meter: String = String(choice["meter"])
	var delta: int = int(keeper.weeks[0]["documents"][doc_index]["outcomes"][verdict][meter])
	keeper.week_index = 0
	keeper.document_index = doc_index
	keeper.crown_trust = 50
	keeper.church_trust = 50
	keeper.archive_integrity = 50
	if meter == "crown":
		keeper.crown_trust = mini(-delta, 50)
	else:
		keeper.church_trust = mini(-delta, 50)
	keeper._show_document(false)
	keeper._on_verdict_chosen(verdict)
	assert(not keeper.pending_threshold_event.is_empty(), "the crossing must queue a service paper")
	var flag_name: String = String(keeper.pending_threshold_event.get("flag", ""))
	assert(not flag_name.is_empty(), "the paper must carry its flag name")
	keeper._on_continue_pressed()
	assert(keeper.event_active, "the paper must be on screen after the note")
	keeper._on_continue_pressed()
	assert(not keeper.event_active, "baseline: the paper has been dismissed")
	assert(keeper.document_index == doc_index + 1, "baseline: the flow moved on")
	keeper.queue_free()
	var reloaded: Control = _spawn_keeper(false)
	assert(reloaded._start_mode == "resume", "unexpected mode: " + reloaded._start_mode)
	reloaded._on_start_pressed()
	assert(not reloaded.event_active, "the paper must not come back after a reload")
	assert(reloaded.threshold_event_week_used, "the week's paper must stay used")
	assert(bool(reloaded.story_flags.get(flag_name, false)), "the threshold flag must survive")
	assert(reloaded.document_index == doc_index + 1, "the flow must stay past the paper")
	var docs_size: int = (reloaded.weeks[0]["documents"] as Array).size()
	if doc_index + 1 < docs_size:
		assert(reloaded.doc_index_label.text == "Документ %d из %d" % [doc_index + 2, docs_size], "unexpected: " + reloaded.doc_index_label.text)
	else:
		assert(reloaded.doc_index_label.text == "Итог недели", "unexpected: " + reloaded.doc_index_label.text)
	reloaded.queue_free()


func test_reload_on_epilogue_offers_only_start_over() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	keeper._show_epilogue()
	assert(not keeper.epilogue_pages.is_empty(), "baseline: the epilogue is on screen")
	keeper.queue_free()
	var reloaded: Control = _spawn_keeper(false)
	assert(reloaded._start_mode == "finished", "a finished story must not offer Continue, got: " + reloaded._start_mode)
	assert(reloaded.start_button.text == "Начать заново", "unexpected text: " + reloaded.start_button.text)
	assert(not reloaded.start_over_button.visible, "the secondary button must be redundant here")
	assert(reloaded.start_hint.text == "История завершена — можно начать новую", "unexpected hint: " + reloaded.start_hint.text)
	assert(reloaded.start_overlay.visible, "the game must wait on the title, not jump into week 1")
	assert(reloaded.epilogue_pages.is_empty(), "nothing may be restored before the player chooses")
	reloaded._on_start_pressed()
	assert(not reloaded.start_overlay.visible, "the fresh run must begin")
	assert(reloaded.week_index == 0 and reloaded.document_index == 0, "a new story starts at week 1")
	var docs_size: int = (reloaded.weeks[0]["documents"] as Array).size()
	assert(reloaded.doc_index_label.text == "Документ 1 из %d" % docs_size, "unexpected: " + reloaded.doc_index_label.text)
	reloaded.queue_free()


func test_start_over_clears_progress_but_keeps_language_and_sound() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	keeper._on_verdict_chosen("save")
	keeper._on_continue_pressed()
	assert(keeper.document_index == 1, "baseline: one verdict has been made")
	keeper._on_lang_pressed()
	keeper._on_mute_pressed()
	var reloaded: Control = _spawn_keeper(false)
	assert(reloaded._start_mode == "resume", "unexpected mode: " + reloaded._start_mode)
	reloaded._on_start_over_pressed()
	assert(reloaded.week_index == 0 and reloaded.document_index == 0, "start over must return to week 1")
	assert(reloaded.crown_trust == reloaded.start_trust, "the meters must be fresh")
	assert(reloaded.church_trust == reloaded.start_trust, "the meters must be fresh")
	assert(reloaded.archive_integrity == reloaded.start_trust, "the meters must be fresh")
	assert(int(reloaded.story_flags.get("forgeries", -1)) == 0, "the flags must be fresh")
	var settings: ConfigFile = ConfigFile.new()
	assert(settings.load(TEST_SETTINGS) == OK, "the settings file must still exist")
	assert(String(settings.get_value("ui", "language", "")) == "en", "start over must not reset the language")
	assert(bool(settings.get_value("audio", "muted", false)), "start over must not reset the sound")
	# the fresh run is itself saved: a further reload resumes at week 1
	var again: Control = _reload(reloaded)
	assert(again._start_mode == "resume", "unexpected mode: " + again._start_mode)
	again._on_start_pressed()
	assert(again.week_index == 0 and again.document_index == 0, "the fresh run must resume at week 1")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	again.queue_free()


func test_reload_on_chronicle_shows_the_chronicle_again() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	var docs_size: int = (keeper.weeks[0]["documents"] as Array).size()
	keeper.document_index = docs_size
	keeper._show_chronicle(false)
	keeper.queue_free()
	var reloaded: Control = _spawn_keeper(false)
	assert(reloaded._start_mode == "resume", "unexpected mode: " + reloaded._start_mode)
	reloaded._on_start_pressed()
	assert(reloaded.doc_index_label.text == "Итог недели", "unexpected: " + reloaded.doc_index_label.text)
	reloaded.queue_free()


func test_broken_save_never_breaks_launch() -> void:
	_clear_files()
	var handle: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	handle.store_string("this is not a config ] [ {")
	handle.close()
	var keeper: Control = _spawn_keeper(false)
	assert(keeper._start_mode == "invalid", "a broken file must not be resumed, got: " + keeper._start_mode)
	assert(keeper.start_button.text == "Начать заново", "unexpected text: " + keeper.start_button.text)
	assert(not keeper.start_over_button.visible, "the secondary button must be redundant here")
	assert(keeper.start_hint.text == "Сохранение повреждено — начните новую историю", "unexpected hint: " + keeper.start_hint.text)
	keeper._on_start_pressed()
	assert(not keeper.start_overlay.visible, "the game must still start")
	assert(keeper.week_index == 0 and keeper.document_index == 0, "a broken save starts a fresh run")
	var docs_size: int = (keeper.weeks[0]["documents"] as Array).size()
	assert(keeper.doc_index_label.text == "Документ 1 из %d" % docs_size, "unexpected: " + keeper.doc_index_label.text)
	keeper.queue_free()


func test_old_version_save_is_treated_as_incompatible() -> void:
	_clear_files()
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "version", 99)
	config.set_value("meta", "saved_at", 1.0)
	config.set_value("run", "stage", "document")
	config.set_value("run", "week", 2)
	config.set_value("run", "doc", 1)
	config.set_value("run", "crown", 50)
	config.set_value("run", "church", 50)
	config.set_value("run", "archive", 50)
	config.set_value("run", "story_flags", {})
	config.set_value("run", "pending_event", {})
	config.save(TEST_SAVE)
	var keeper: Control = _spawn_keeper(false)
	assert(keeper._start_mode == "invalid", "an old version must not be resumed, got: " + keeper._start_mode)
	assert(keeper.start_button.text == "Начать заново", "unexpected text: " + keeper.start_button.text)
	keeper._on_start_pressed()
	assert(keeper.week_index == 0 and keeper.document_index == 0, "an old save starts a fresh run")
	keeper.queue_free()
