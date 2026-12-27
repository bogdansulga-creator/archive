## Layout budget tests: every document and chronicle must fit the sheet's text
## area in both languages, and no zone caption may outgrow its button.
##
## Measured the way the game lays the text out: the fallback font is wrapped to
## the sheet's inner width (760 - 2 * 38) and the line-spacing constant (10 px
## for documents, 8 px for chronicles) is added between the lines.
extends Node


const SHEET_INNER_WIDTH: float = 684.0
const DOC_FONT_SIZE: int = 20
const DOC_LINE_SPACING: float = 10.0
const CHRONICLE_FONT_SIZE: int = 19
const CHRONICLE_LINE_SPACING: float = 8.0
## Height budget of the DocText block inside the sheet layout.
const TEXT_BUDGET_PX: float = 534.0
## Zone captions: three buttons in a row of 684 px minus two 22 px gaps, so a
## button is ~213 px wide. With an icon a caption has ~163 px of room; custom
## captions come without icons and may use ~205 px.
const DEFAULT_CAPTION_LIMIT_PX: float = 158.0
const CUSTOM_CAPTION_LIMIT_PX: float = 200.0
const ZONE_CAPTION_FONT_SIZE: int = 19


func _keeper() -> Object:
	var script: GDScript = load("res://main.gd")
	return script.new()


func _wrapped_height(text: String, p_width: float, p_font_size: int, p_line_spacing: float) -> float:
	var font: Font = ThemeDB.fallback_font
	var size: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, p_width, p_font_size)
	var line_height: float = font.get_height(p_font_size)
	var lines: int = int(round(size.y / line_height))
	return size.y + float(maxi(lines - 1, 0)) * p_line_spacing


func test_documents_fit_the_sheet_budget() -> void:
	var keeper: Object = _keeper()
	var problems: Array[String] = []
	for lang in ["ru", "en"]:
		keeper.current_language = lang
		for i in keeper.weeks.size():
			var docs: Array = keeper.weeks[i]["documents"]
			for j in docs.size():
				for selda in [true, false]:
					var text: String = keeper.compose_document_text(docs[j], selda)
					var height: float = _wrapped_height(text, SHEET_INNER_WIDTH, DOC_FONT_SIZE, DOC_LINE_SPACING)
					if height > TEXT_BUDGET_PX:
						problems.append("%s w%d d%d selda=%s: %.0f px" % [lang, i + 1, j + 1, selda, height])
	keeper.free()
	assert(problems.is_empty(), "documents exceed the %d px budget: %s" % [int(TEXT_BUDGET_PX), problems])


func test_chronicles_fit_the_sheet_budget() -> void:
	var keeper: Object = _keeper()
	var flag_sets: Array[Dictionary] = [
		{},
		{"selda": "banned", "igumen": "denounced", "captain": "supported", "teo": "complicit", "forgeries": 2, "first_sheet": "kept"},
		{"selda": "free", "igumen": "shielded", "captain": "shaky", "teo": "ok", "forgeries": 4, "first_sheet": "hidden"},
		{"selda": "licensed_by_forgery", "igumen": "cleared", "captain": "denied", "teo": "complicit", "forgeries": 3, "first_sheet": "given"},
		{"selda": "taken_by_church", "igumen": "pleased", "captain": "denied", "teo": "complicit", "forgeries": 1, "first_sheet": "given"},
		{"selda": "protected_by_forgery", "igumen": "deceived", "captain": "supported", "teo": "ok", "forgeries": 6, "first_sheet": "kept"},
		{"selda": "untouched", "igumen": "spurned", "captain": "shaky", "teo": "complicit", "forgeries": 2, "first_sheet": "hidden"}
	]
	var problems: Array[String] = []
	for lang in ["ru", "en"]:
		keeper.current_language = lang
		for i in keeper.weeks.size():
			var week: Dictionary = keeper.weeks[i]
			if (week.get("chronicle", []) as Array).is_empty():
				continue
			for fs_index in flag_sets.size():
				var flags: Dictionary = {"selda": "unknown", "igumen": "unknown", "captain": "unknown", "teo": "ok", "forgeries": 0, "first_sheet": "none"}
				for key in flag_sets[fs_index]:
					flags[key] = flag_sets[fs_index][key]
				var lines: Array = keeper.compose_chronicle(week, flags)
				if lines.is_empty():
					continue
				var text: String = "\n".join(lines)
				var height: float = _wrapped_height(text, SHEET_INNER_WIDTH, CHRONICLE_FONT_SIZE, CHRONICLE_LINE_SPACING)
				if height > TEXT_BUDGET_PX:
					problems.append("%s week%d set%d: %.0f px" % [lang, i + 1, fs_index, height])
	keeper.free()
	assert(problems.is_empty(), "chronicles exceed the %d px budget: %s" % [int(TEXT_BUDGET_PX), problems])


func test_zone_captions_fit_their_buttons() -> void:
	var keeper: Object = _keeper()
	var font: Font = ThemeDB.fallback_font
	var defaults: Dictionary = {"save": "Сохранить", "fake": "Подделать", "burn": "Уничтожить"}
	var problems: Array[String] = []
	for lang in ["ru", "en"]:
		keeper.current_language = lang
		for i in keeper.weeks.size():
			var docs: Array = keeper.weeks[i]["documents"]
			for j in docs.size():
				var doc: Dictionary = docs[j]
				var custom: bool = doc.has("choice_labels")
				var labels: Dictionary = doc.get("choice_labels", {})
				var limit: float = CUSTOM_CAPTION_LIMIT_PX if custom else DEFAULT_CAPTION_LIMIT_PX
				for zone in ["save", "fake", "burn"]:
					var caption: String = keeper._loc(String(labels.get(zone, defaults[zone])))
					var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, ZONE_CAPTION_FONT_SIZE).x
					if width > limit:
						problems.append("%s w%d d%d %s: %.0f px «%s»" % [lang, i + 1, j + 1, zone, width, caption])
	keeper.free()
	assert(problems.is_empty(), "zone captions outgrow their buttons: %s" % [problems])
