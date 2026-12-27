## Start screen and sound tests.
##
## The title overlay must hold the game still until the first click; that
## click builds the audio system (on the web it is also the gesture the
## browser needs before it allows any sound at all) and starts the run.
## The mute switch silences the Master bus and is remembered between runs.
## Settings are redirected to a scratch file, so a test run never touches
## the player's real user://settings.cfg.
extends Node


const MAIN_SCENE_PATH: String = "res://main.tscn"
const TEST_DIR: String = "user://test_tmp"
const TEST_SETTINGS: String = "user://test_tmp/settings_test.cfg"


func _clear_test_file() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for file_name in ["settings_test.cfg", "savegame_test.cfg"]:
		if dir.file_exists(file_name):
			dir.remove(file_name)


func _spawn_keeper(p_clear: bool = true) -> Control:
	if p_clear:
		_clear_test_file()
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	var keeper: Control = scene.instantiate()
	keeper.settings_path = TEST_SETTINGS
	keeper.save_path = "user://test_tmp/savegame_test.cfg"
	add_child(keeper)
	keeper.current_language = "ru"
	keeper._apply_locale()
	return keeper


func _any_ambience_playing(keeper: Control) -> bool:
	for player in keeper._amb_players:
		if (player as AudioStreamPlayer).playing:
			return true
	return false


func test_title_screen_holds_until_first_click() -> void:
	var keeper: Control = _spawn_keeper()
	assert(keeper.start_overlay.visible, "the title overlay must show on launch")
	assert(not keeper.audio_unlocked, "audio must stay locked before the click")
	assert(keeper._amb_players.is_empty(), "no audio players may exist before the click")
	assert(keeper._amb_week == -1, "no ambience may be chosen before the click")
	assert(not _any_ambience_playing(keeper), "nothing may play before the click")
	assert(not keeper.sheet.visible, "the play field must stay hidden behind the title")
	assert(not keeper.under_row.visible, "the bottom row must stay hidden behind the title")
	keeper.queue_free()


func test_first_click_starts_run_and_audio() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	assert(not keeper.start_overlay.visible, "the overlay must close on the click")
	assert(keeper.audio_unlocked, "the click must unlock audio")
	assert(keeper._amb_players.size() == 2, "two ambience voices must be built")
	assert(keeper._amb_week == 0, "week 1 ambience must be chosen")
	var active: AudioStreamPlayer = keeper._amb_players[keeper._amb_active]
	assert(active.stream != null, "the ambience stream must load")
	assert(active.playing, "ambience must actually play after the click")
	assert(keeper.week_index == 0 and keeper.document_index == 0, "the run must start at week 1, first document")
	assert(keeper.sheet.visible, "the play field must come back after the click")
	assert(keeper.under_row.visible, "the bottom row must come back after the click")
	keeper.queue_free()


func test_mute_switches_and_survives_a_restart() -> void:
	var keeper: Control = _spawn_keeper()
	keeper._on_start_pressed()
	var master_bus: int = AudioServer.get_bus_index("Master")
	keeper._on_mute_pressed()
	assert(AudioServer.is_bus_mute(master_bus), "mute must silence the Master bus")
	assert(keeper.mute_button.text == "Звук: выкл", "unexpected text: " + keeper.mute_button.text)
	keeper._on_mute_pressed()
	assert(not AudioServer.is_bus_mute(master_bus), "the second press must bring sound back")
	assert(keeper.mute_button.text == "Звук: вкл", "unexpected text: " + keeper.mute_button.text)
	keeper._on_mute_pressed()
	keeper.queue_free()
	var keeper2: Control = _spawn_keeper(false)
	assert(keeper2.muted, "the mute flag must survive a restart")
	keeper2._on_start_pressed()
	assert(AudioServer.is_bus_mute(master_bus), "the saved mute must come back on launch")
	keeper2._on_mute_pressed()
	assert(not AudioServer.is_bus_mute(master_bus), "cleanup: the other tests expect sound on")
	keeper2.queue_free()


func test_sound_texts_translate() -> void:
	var keeper: Control = _spawn_keeper()
	assert(keeper.mute_button.text == "Звук: вкл", "unexpected text: " + keeper.mute_button.text)
	assert(keeper.start_button.text == "Нажмите, чтобы начать", "unexpected text: " + keeper.start_button.text)
	assert(keeper.start_title.text == "Смотритель архива", "unexpected text: " + keeper.start_title.text)
	keeper.current_language = "en"
	keeper._apply_locale()
	assert(keeper.mute_button.text == "Sound: on", "unexpected text: " + keeper.mute_button.text)
	assert(keeper.start_button.text == "Click to begin", "unexpected text: " + keeper.start_button.text)
	assert(keeper.start_hint.text == "Sound will start after you begin", "unexpected text: " + keeper.start_hint.text)
	assert(keeper.start_title.text == "Archive Keeper", "unexpected text: " + keeper.start_title.text)
	keeper._on_mute_pressed()
	assert(keeper.mute_button.text == "Sound: off", "unexpected text: " + keeper.mute_button.text)
	keeper._on_mute_pressed()
	keeper.queue_free()
