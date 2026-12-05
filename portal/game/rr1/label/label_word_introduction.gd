class_name LabelWordIntroduction
extends RefCounted

const HIGHLIGHT_LAYER = 15
const WORD_PAUSE_TICKS = 10

var screen: Rr1Screen = null
var board: LabelBoard = null
var rabbit: LabelRabbit = null
var skip_requested = false

static func create(introduction_screen: Rr1Screen, introduction_board: LabelBoard, introduction_rabbit: LabelRabbit) -> LabelWordIntroduction:
	var introduction = LabelWordIntroduction.new()
	introduction.screen = introduction_screen
	introduction.board = introduction_board
	introduction.rabbit = introduction_rabbit
	return introduction

func run(rules: LabelRules) -> bool:
	skip_requested = false
	var finished = await _introduce(rules)
	if not finished and screen.sequence.is_cancelled():
		return false
	if skip_requested:
		screen.stop_sound()
	board.hide_monitor_highlight()
	rabbit.hide_dog()
	return true

func is_skip_requested() -> bool:
	return skip_requested

func _introduce(rules: LabelRules) -> bool:
	var lines = Rr1Assets.LABEL_ROUND_START_LINES
	if not await _dog_say_unless_skipped(lines[screen.stage.random.randi_range(0, lines.size() - 1)]):
		return false
	if not await _pause():
		return false
	for word_index in LabelRules.WORD_COUNT:
		board.show_monitor_highlight(word_index, HIGHLIGHT_LAYER)
		if not await _dog_say_unless_skipped(Rr1Words.spoken_word(rules.records[word_index])):
			return false
		if word_index < LabelRules.WORD_COUNT - 1 and not await _pause():
			return false
	return true

func _pause() -> bool:
	var waited = await screen.sequence.wait_ticks_unless(WORD_PAUSE_TICKS, is_skip_requested)
	return waited and not skip_requested

func _dog_say_unless_skipped(key: String) -> bool:
	screen.start_line(key)
	rabbit.talk()
	var channel = screen.sound_channel()
	var waited = await screen.sequence.until(func(): return skip_requested or channel == null or not channel.is_playing())
	return waited and not skip_requested
