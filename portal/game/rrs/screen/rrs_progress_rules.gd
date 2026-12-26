class_name RrsProgressRules
extends RefCounted

const LOW_SCORE_DIVISOR = 4
const BIG_STEP = 10
const SMALL_STEP = 1
const BIG_STEP_ABOVE = 20
const NUMBER_PLACEHOLDER = "%ld"

static func composition_for(earned: int, possible: int, random: RandomNumberGenerator) -> String:
	if earned < possible / LOW_SCORE_DIVISOR:
		return RrsAssets.PROGRESS_LOW_SCORE_COMPOSITION
	return RrsAssets.PROGRESS_COMPOSITIONS[random.randi_range(0, RrsAssets.PROGRESS_COMPOSITIONS.size() - 1)]

static func count_step(shown: int, target: int) -> int:
	var step = BIG_STEP if absi(target - shown) > BIG_STEP_ABOVE else SMALL_STEP
	return int(move_toward(shown, target, step))

static func speech_for(table: Dictionary, old_rank: int, new_rank: int, first_visit_heard: bool, stage_rose: bool) -> Array:
	var entries: Array = []
	if new_rank > old_rank:
		entries = table.new_rank[old_rank]
	elif not first_visit_heard:
		entries = table.first_visit
	elif stage_rose:
		entries = table.new_stage[old_rank]
	return entries.map(func(entry): return str(entry.sound))

static func text_rows(result: Dictionary, words: RrsWords) -> Array:
	var lines: Dictionary = words.table(RrsAssets.TABLE_PROGRESS).lines
	var rows: Array = []
	var activity_top = RrsAssets.PROGRESS_HEADING_TOP
	var bonus_top = RrsAssets.PROGRESS_EARNED_TOP
	if result.points_possible != 0:
		activity_top = RrsAssets.PROGRESS_ACTIVITY_TOP
		bonus_top = RrsAssets.PROGRESS_BONUS_TOP
		var earned_text = words.ui_string(RrsAssets.UI_PROGRESS_POINTS_EARNED)
		for number in [maxi(result.points_earned, 0), result.points_possible]:
			var found = earned_text.find(NUMBER_PLACEHOLDER)
			if found >= 0:
				earned_text = earned_text.substr(0, found) + str(number) + earned_text.substr(found + NUMBER_PLACEHOLDER.length())
		rows.append(_row(words.ui_string(RrsAssets.UI_PROGRESS_POINTS_HEADING), lines.points_heading, RrsAssets.PROGRESS_HEADING_TOP, RrsInkText.Alignment.CENTER))
		rows.append(_row(earned_text, lines.points_earned, RrsAssets.PROGRESS_EARNED_TOP, RrsInkText.Alignment.CENTER))
	rows.append(_row(words.ui_string(RrsAssets.UI_PROGRESS_ACTIVITY_POINTS_LABEL), lines.activity_points_label, activity_top, RrsInkText.Alignment.RIGHT))
	rows.append(_row(str(result.activity_points), lines.activity_points, activity_top, RrsInkText.Alignment.RIGHT))
	if result.bonus_points >= 0:
		rows.append(_row(words.ui_string(RrsAssets.UI_PROGRESS_BONUS_POINTS_LABEL), lines.bonus_points_label, bonus_top, RrsInkText.Alignment.RIGHT))
		rows.append(_row(str(result.bonus_points), lines.bonus_points, bonus_top, RrsInkText.Alignment.RIGHT))
	return rows

static func _row(text: String, line: Dictionary, top: int, alignment: RrsInkText.Alignment) -> Dictionary:
	return {"text": text, "anchor": int(line.left), "top": top, "alignment": alignment}
