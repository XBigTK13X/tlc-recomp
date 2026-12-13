class_name Rr3TextRuns
extends RefCounted

const CONTROL_PATTERN = "ÿ([^ÿ]*)ÿ|%s"
const VALUE_MARK = "%s"
const CENTER_CODE = 5
const INK_CODE = 3

static func build(template: String, values: Array, start_ink: int, centered: bool = false) -> Array[TlcTextBlock.Run]:
	var runs: Array[TlcTextBlock.Run] = []
	var ink = start_ink
	var is_centered = centered
	var remaining = values.duplicate()
	var cursor = 0
	for found in RegEx.create_from_string(CONTROL_PATTERN).search_all(template):
		_append(runs, template.substr(cursor, found.get_start() - cursor), ink, is_centered)
		cursor = found.get_end()
		if found.get_string() == VALUE_MARK:
			_append(runs, str(remaining.pop_front()) if not remaining.is_empty() else "", ink, is_centered)
			continue
		var control = found.get_string(1)
		if control.unicode_at(0) == CENTER_CODE:
			is_centered = true
		elif control.unicode_at(0) == INK_CODE and control.length() > 1:
			ink = control.unicode_at(1) - 1
	_append(runs, template.substr(cursor), ink, is_centered)
	return runs

static func _append(runs: Array[TlcTextBlock.Run], text: String, ink: int, centered: bool) -> void:
	if text != "":
		runs.append(TlcTextBlock.text_run(text, ink, false, centered))
