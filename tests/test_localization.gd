## Localization tests.
##
## The English translation lives in LocaleEn.STRINGS: every key is the exact
## Russian source line, so the game data never changes. These tests keep the
## dictionary complete and free of Russian text, and prove that the in-game
## language switch re-renders the screens without touching the progress.
extends Node


const LOCALE_EN: GDScript = preload("res://locale/locale_en.gd")
const MAIN_SCENE_PATH: String = "res://main.tscn"


func _cyrillic(text: String) -> bool:
	for i in text.length():
		var c: int = text.unicode_at(i)
		if c == 0x0401 or c == 0x0451 or (c >= 0x0410 and c <= 0x044F):
			return true
	return false


## Every translatable string in the exported game data (mirrors the audit).
func _collect_data_strings() -> Array[String]:
	var script: GDScript = load("res://main.gd")
	var keeper: Object = script.new()
	var found: Array[String] = []
	var stack: Array = []
	for prop in script.get_script_property_list():
		if not (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		stack.append(keeper.get(String(prop["name"])))
	while not stack.is_empty():
		var value: Variant = stack.pop_back()
		match typeof(value):
			TYPE_STRING:
				var s: String = String(value)
				if not s.is_empty() and not s.begins_with("res://"):
					found.append(s)
			TYPE_ARRAY:
				for item in (value as Array):
					stack.append(item)
			TYPE_DICTIONARY:
				var dict: Dictionary = value
				for key in dict:
					stack.append(dict[key])
	keeper.free()
	return found


## All texts currently visible on the game screen.
func _scan_screen(keeper: Control) -> Array[String]:
	var nodes: Array = [
		keeper.doc_index_label, keeper.doc_title, keeper.doc_text,
		keeper.week_line, keeper.week_title, keeper.flavor_label,
		keeper.theo_label, keeper.consequence_label,
		keeper.save_zone_label, keeper.fake_zone_label, keeper.burn_zone_label,
		keeper.continue_button, keeper.restart_button,
		keeper.app_name_label, keeper.crown_name_label,
		keeper.church_name_label, keeper.archive_name_label,
		keeper.endings_seen_label,
		keeper.endings_names_label,
		keeper.mute_button, keeper.start_button, keeper.start_over_button,
		keeper.start_title, keeper.start_hint
	]
	var problems: Array[String] = []
	for node in nodes:
		var text: String = String(node.get("text"))
		if _cyrillic(text):
			problems.append(text.substr(0, 60))
	return problems


## The language tests must not depend on the player's real settings file,
## so every spawned keeper reads its language from a scratch copy.
func _spawn_keeper() -> Control:
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	var keeper: Control = scene.instantiate()
	keeper.settings_path = "user://test_tmp/settings_localization_test.cfg"
	keeper.save_path = "user://test_tmp/savegame_localization_test.cfg"
	add_child(keeper)
	return keeper


func test_dictionary_covers_every_data_string() -> void:
	var missing: Array[String] = []
	for s in _collect_data_strings():
		if _cyrillic(s) and not LOCALE_EN.STRINGS.has(s):
			missing.append(s.substr(0, 60))
	assert(missing.is_empty(), "dictionary misses %d strings, e.g. %s" % [missing.size(), missing])


func test_dictionary_values_are_english() -> void:
	var problems: Array[String] = []
	for key in LOCALE_EN.STRINGS:
		var value: String = String(LOCALE_EN.STRINGS[key])
		if value.is_empty() or _cyrillic(value):
			problems.append(String(key).substr(0, 40))
	assert(problems.is_empty(), "russian or empty dictionary values: %s" % [problems])


func test_english_run_has_no_russian_on_screen() -> void:
	var keeper: Control = _spawn_keeper()
	keeper.current_language = "en"
	keeper._apply_locale()
	var problems: Array[String] = []
	var flag_sets: Array[Dictionary] = [
		{},
		{"selda": "banned", "igumen": "pleased", "captain": "supported", "teo": "complicit", "first_sheet": "kept", "forgeries": 2},
		{"selda": "free", "igumen": "spurned", "captain": "shaky", "teo": "ok", "first_sheet": "given", "forgeries": 4}
	]
	for i in keeper.weeks.size():
		var week: Dictionary = keeper.weeks[i]
		var docs: Array = week["documents"]
		for j in docs.size():
			keeper.week_index = i
			keeper.document_index = j
			for flag_set in flag_sets:
				for selda_state in [true, false]:
					keeper.story_flags = {"selda": "unknown", "igumen": "unknown", "captain": "unknown", "teo": "ok", "forgeries": 0, "first_sheet": "none"}
					for key in flag_set:
						keeper.story_flags[key] = flag_set[key]
					keeper.selda_saved = selda_state
					keeper._show_document(false)
					problems.append_array(_scan_screen(keeper))
					for verdict in ["save", "fake", "burn"]:
						keeper._last_verdict = verdict
						keeper._apply_post_verdict_note()
						problems.append_array(_scan_screen(keeper))
		if not (week.get("chronicle", []) as Array).is_empty():
			for flag_set in flag_sets:
				keeper.story_flags = {"selda": "unknown", "igumen": "unknown", "captain": "unknown", "teo": "ok", "forgeries": 0, "first_sheet": "none"}
				for key in flag_set:
					keeper.story_flags[key] = flag_set[key]
				keeper._show_chronicle(false)
				problems.append_array(_scan_screen(keeper))
	for event in keeper.threshold_events:
		keeper._render_threshold_event(event, false)
		problems.append_array(_scan_screen(keeper))
	keeper.queue_free()
	assert(problems.is_empty(), "russian text on english screens: %s" % [problems])


func test_epilogue_texts_are_english() -> void:
	var keeper: Control = _spawn_keeper()
	keeper.current_language = "en"
	var problems: Array[String] = []
	var flag_variants: Array[Dictionary] = [
		{},
		{"crown_high": true, "church_high": true},
		{"crown_fallen": true, "church_fallen": true},
		{"archive_inviolable": true}
	]
	for destroyed in [false, true]:
		for forged in [false, true]:
			for revealed in [false, true]:
				for crown in [0, 50, 100]:
					for church in [0, 50, 100]:
						for archive in [0, 40, 80, 100]:
							for sheet in ["none", "kept", "hidden", "given"]:
								for teo_state in ["ok", "complicit"]:
									for variant in flag_variants:
										var flags: Dictionary = variant.duplicate()
										flags["first_sheet"] = sheet
										flags["teo"] = teo_state
										var content: Dictionary = keeper.compose_epilogue(destroyed, revealed, forged, crown, church, archive, flags)
										var texts: Array = [String(content["index"]), String(content["title"])]
										texts.append_array(content["pages"])
										for text in texts:
											if _cyrillic(String(text)):
												problems.append(String(text).substr(0, 60))
	keeper.queue_free()
	assert(problems.is_empty(), "russian text in english epilogues: %s" % [problems])


func test_language_switch_keeps_progress() -> void:
	var keeper: Control = _spawn_keeper()
	# The baseline is fixed explicitly: the remembered language in a player's
	# settings file must not decide whether this test passes.
	keeper.current_language = "ru"
	keeper._apply_locale()
	keeper.week_index = 1
	keeper.document_index = 2
	keeper.crown_trust = 64
	keeper._show_document(false)
	var title_ru: String = keeper.doc_title.text
	var text_ru: String = keeper.doc_text.text
	assert(_cyrillic(title_ru), "baseline title must be russian while the language is ru")
	keeper.current_language = "en"
	keeper._refresh_view()
	assert(keeper.week_index == 1 and keeper.document_index == 2, "switch must keep the document")
	assert(keeper.crown_trust == 64, "switch must keep the meters")
	assert(keeper.doc_title.text != title_ru, "title must change language")
	assert(not _cyrillic(keeper.doc_text.text), "english document must have no russian")
	keeper.current_language = "ru"
	keeper._refresh_view()
	assert(keeper.doc_title.text == title_ru, "switching back must restore the russian title")
	assert(keeper.doc_text.text == text_ru, "switching back must restore the russian text")
	keeper.queue_free()
