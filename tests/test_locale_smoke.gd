## Runner sanity test: proves the test runner picks up test methods and the
## project's main scene stays loadable.
extends Node


func test_main_scene_loads() -> void:
	var scene: PackedScene = load("res://main.tscn")
	assert(scene != null, "main.tscn must load")


func test_dictionary_available() -> void:
	var locale_en: GDScript = load("res://locale/locale_en.gd")
	assert(locale_en != null, "locale_en.gd must load")
	var strings: Dictionary = locale_en.get_script_constant_map()["STRINGS"]
	assert(strings.size() > 200, "English dictionary must hold the full game text")
