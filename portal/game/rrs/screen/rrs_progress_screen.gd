class_name RrsProgressScreen
extends RrsScreen

enum Phase { COUNTING, SPEAKING, WAITING }

const FIGURE_LAYER = 1
const MARK_LAYER = 10
const PLATE_LAYER = 30
const TEXT_LAYER = 50
const STAGE_PICTURE_EVENT = 1

var table: Dictionary = {}
var result: Dictionary = {}
var phase = Phase.COUNTING
var composition_key = ""
var figure: TlcActor = null
var stages: TlcActor = null
var marks: Array[TlcActor] = []
var rank_picture: TlcActor = null
var rank_text: RrsInkText = null
var text_rows: Array = []
var lines: Array = []
var line_key = ""
var shows_new_rank = false
var has_left = false
var stage_rose = false
var _line_handle = TlcSoundPool.NO_HANDLE
var _lines_started = 0
var _count_timer: TlcStepTimer = null
var _count_delay = RrsAssets.PROGRESS_COUNT_DELAY_MILLISECONDS
var _counting_handle = TlcSoundPool.NO_HANDLE
var _blink_milliseconds = 0
var _music: TlcMusicPlayer = null

func enter() -> void:
	table = words().table(RrsAssets.TABLE_PROGRESS)
	_commit()
	composition_key = RrsProgressRules.composition_for(result.points_earned, result.points_possible, session().random)
	_build()
	_count_timer = TlcStepTimer.create(RrsAssets.PROGRESS_COUNT_MILLISECONDS)
	_music = module.host.use_music_player()
	_music.stop()
	_music.seamless_loops = true
	_music.play(str(table.music_by_rank.sounds[result.old_rank]), true)
	module.apply_music()

func exit() -> void:
	silence_sounds()
	_music.stop()

func allows_options() -> bool:
	return not has_left and session().has_active()

func allows_quit_question() -> bool:
	return not has_left

func open_quit_question() -> void:
	silence_sounds()
	super()

func on_advance(milliseconds: int) -> void:
	_blink(milliseconds)
	if has_left or not is_top_screen():
		return
	match phase:
		Phase.COUNTING:
			_count(milliseconds)
		Phase.SPEAKING:
			_speak()

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		leave()
	return true

func on_key_event(event: InputEventKey) -> bool:
	if event.echo or has_left or shell_key(event):
		return true
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
		leave()
	return true

func handle_back() -> void:
	if not has_left:
		open_quit_question()

func leave() -> void:
	if has_left:
		return
	has_left = true
	silence_sounds()
	session().drop_unfinished()
	module.open_stop()

func newest_mark() -> TlcActor:
	return marks.back() if not marks.is_empty() else null

func _commit() -> void:
	var old_stage = int(session().record().get("stage", 0))
	result = session().commit_result()
	if result.is_empty():
		result = {"old_total": 0, "old_rank": 0, "total": 0, "rank": 0, "stage": 0, "points_earned": 0, "points_possible": 0, "activity_points": 0, "bonus_points": 0}
	else:
		session().save()
	result["rewarded"] = int(session().record().get("rewarded", 0))
	stage_rose = result.rewarded > old_stage

func _build() -> void:
	var view = composition(composition_key)
	view.build(self, FIGURE_LAYER)
	for row_index in view.rows.size():
		var actor = view.row_actor(row_index)
		if str(view.rows[row_index].key) == RrsAssets.PROGRESS_STAGES_SHEET:
			stages = actor
		else:
			figure = actor
	figure.play(FIRST_TRACK)
	figure.resume()
	stages.show_event(STAGE_PICTURE_EVENT)
	for ii in result.rewarded:
		var mark = create_actor(RrsAssets.PROGRESS_STAGES_SHEET, MARK_LAYER + ii)
		mark.set_base_position(stages.base_position)
		mark.show_event(ii + RrsAssets.PROGRESS_FIRST_STAGE_EVENT)
		marks.append(mark)
	rank_picture = create_actor(RrsAssets.BEZEL_RANK_SHEET, FIGURE_LAYER)
	rank_picture.place_corner(RrsAssets.PROGRESS_RANK_POSITION)
	rank_picture.show_event(result.old_rank + RrsAssets.BEZEL_FIRST_RANK_EVENT)
	score_plate = RrsScorePlate.create(self, RrsScorePlate.Kind.TOTAL, result.old_total, PLATE_LAYER)
	rank_text = _text(words().ui_string(RrsAssets.ui_rank(result.old_rank)), int(table.lines.rank_name.left), RrsAssets.PROGRESS_RANK_TOP, RrsInkText.Alignment.LEFT)
	text_rows = RrsProgressRules.text_rows(result, words())
	for row in text_rows:
		row["ink_text"] = _text(row.text, row.anchor, row.top, row.alignment)

func _text(value: String, anchor: int, top: int, alignment: RrsInkText.Alignment) -> RrsInkText:
	var point = Vector2i(anchor, top + RrsAssets.PROGRESS_TEXT_BASELINE)
	return RrsInkText.create(self, RrsAssets.SHELL_PROGRESS_FONT, value, RrsAssets.BEZEL_POINTS_INK, point, alignment, TEXT_LAYER)

func _blink(milliseconds: int) -> void:
	if not stage_rose or marks.is_empty():
		return
	_blink_milliseconds += milliseconds
	var is_lit = (_blink_milliseconds / RrsAssets.PROGRESS_BLINK_MILLISECONDS) % 2 == 1
	var event_index = marks.size() - 1 + RrsAssets.PROGRESS_FIRST_STAGE_EVENT + (RrsAssets.PROGRESS_BLINK_EVENT_STEP if is_lit else 0)
	if newest_mark().event_index != event_index:
		newest_mark().show_event(event_index)

func _count(milliseconds: int) -> void:
	if score_plate.value == result.total:
		_finish_counting()
		return
	if _count_delay > 0:
		_count_delay -= milliseconds
		if _count_delay > 0:
			return
	elif not _count_timer.advance(milliseconds):
		return
	if not module.host.sound_pool.is_active(_counting_handle):
		_counting_handle = play_sound(str(table.counting.sound), TlcSoundChannel.Category.EFFECT, true)
	score_plate.set_value(RrsProgressRules.count_step(score_plate.value, result.total))
	if score_plate.value == result.total:
		_finish_counting()

func _finish_counting() -> void:
	stop_sound_key(str(table.counting.sound))
	lines = RrsProgressRules.speech_for(table, result.old_rank, result.rank, session().first_visit_heard, stage_rose)
	if result.rank <= result.old_rank and not session().first_visit_heard:
		session().first_visit_heard = true
	shows_new_rank = result.rank > result.old_rank
	phase = Phase.SPEAKING
	if lines.is_empty():
		_show_new_rank()
	_speak()

func _speak() -> void:
	if line_key != "" and module.host.sound_pool.is_active(_line_handle):
		return
	if _lines_started >= lines.size():
		line_key = ""
		_show_new_rank()
		phase = Phase.WAITING
		return
	line_key = lines[_lines_started]
	_lines_started += 1
	_line_handle = play_sound(line_key, TlcSoundChannel.Category.SPEECH)
	if _lines_started == 2:
		_show_new_rank()

func _show_new_rank() -> void:
	if not shows_new_rank:
		return
	shows_new_rank = false
	rank_picture.show_event(result.rank + RrsAssets.BEZEL_FIRST_RANK_EVENT)
	rank_text.set_text(words().ui_string(RrsAssets.ui_rank(result.rank)))
