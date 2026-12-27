## Temporary preview harness (not a test): shows one late-game screen with a
## fixed state so the layout can be checked in a live run. Deleted after use.
extends Node


@export var mode: String = "epilogue"
@export var language: String = "ru"


func _ready() -> void:
	var keeper: Control = load("res://main.tscn").instantiate()
	add_child(keeper)
	keeper.endings_seen_path = "user://test_tmp/preview_endings.cfg"
	keeper.current_language = language
	keeper._apply_locale()
	# seed a few opened endings so the collection line shows a real list
	for ending_id in ["silence", "crown", "church", "archive_walls", "destroyed_burned"]:
		keeper.mark_ending_seen(ending_id)
	keeper.crown_trust = 100
	keeper.church_trust = 65
	keeper.archive_integrity = 100
	keeper.story_flags = {
		"selda": "untouched", "igumen": "spurned", "captain": "shaky",
		"teo": "ok", "forgeries": 0, "first_sheet": "kept",
		"archive_inviolable": true, "crown_high": true
	}
	keeper.week_index = 2
	keeper._update_meters()
	if mode == "chronicle":
		keeper.story_flags = {
			"selda": "untouched", "igumen": "spurned", "captain": "shaky",
			"teo": "complicit", "forgeries": 2, "first_sheet": "hidden"
		}
		keeper._show_chronicle(false)
	else:
		keeper.week_index = 3
		keeper._show_epilogue()
		keeper.epilogue_page = keeper.epilogue_pages.size() - 1
		keeper._show_epilogue_page(false)
		if mode == "inventory":
			keeper._show_endings_inventory(false)
