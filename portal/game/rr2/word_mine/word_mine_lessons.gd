class_name Rr2WordMineLessons
extends RefCounted

const SKIPPED_WIPE_TICKS = 5

var screen: Rr2WordMineScreen
var sending: bool = false
var round_started: bool = false
var _is_intro: bool = false
var _tile_index: int = 0

static func create(lesson_screen: Rr2WordMineScreen) -> Rr2WordMineLessons:
	var lessons = Rr2WordMineLessons.new()
	lessons.screen = lesson_screen
	return lessons

func run_intro() -> void:
	_is_intro = true
	round_started = false
	var level = screen.rules.level
	if await _run(Rr2WordMineScripts.INTRO_LESSONS[level], Rr2Assets.WORD_MINE_LESSON_SPEECH[level]):
		screen.finish_lesson()

func run_help(steps: Array, lines: Array) -> void:
	_is_intro = false
	if await _run(steps, lines):
		_restore_prompt()
		screen.finish_lesson()

func skip() -> void:
	screen.reset_sequence()
	_clear()
	if _is_intro and not round_started:
		screen.lock_input()
		if await screen.resolution.wipe(SKIPPED_WIPE_TICKS):
			screen.finish_lesson()
			screen.start_round()
		return
	_restore_prompt()
	screen.finish_lesson()

func _run(steps: Array, lines: Array) -> bool:
	for step in steps:
		if not await _run_step(step, lines):
			return false
	return true

func _run_step(step: Dictionary, lines: Array) -> bool:
	var board = screen.board
	if step.has("body"):
		board.set_body(step.body)
	match step.get("action", Rr2WordMineScripts.Action.SPEAK):
		Rr2WordMineScripts.Action.SEND:
			return await _send(step.tile)
		Rr2WordMineScripts.Action.TYPE:
			return await _type(step)
		Rr2WordMineScripts.Action.WIPE:
			return await screen.resolution.wipe(Rr2WordMineResolution.WIPE_TICKS)
		Rr2WordMineScripts.Action.NEW_ROUND:
			if not screen.new_round():
				return false
			round_started = true
	if step.has("highlight"):
		screen.word_sign.show_prompt(screen.rules.current, screen.rules.typed)
		screen.word_sign.highlight()
	if step.has("mark"):
		_tile_index = step.mark
		board.set_selection(_tile_index)
	if step.has("burst"):
		board.play_tile_burst(_tile_index)
	if not step.has("line"):
		return true
	screen.head_list.start(_head_values(step))
	screen.play_speech(_line(step.line, lines))
	return await screen.sequence.until(_has_spoken)

func _send(tile_index: int) -> bool:
	var board = screen.board
	_tile_index = tile_index
	sending = true
	board.set_selection(-1)
	var cart = board.send_tile(tile_index)
	screen.play_effect(Rr2Assets.WORD_MINE_CART_LEAVES_SOUND)
	if not await screen.sequence.until_held(cart):
		return false
	cart.hide_actor()
	if not await screen.resolution.send_answer_cart():
		return false
	var typing = screen.rules.level == Rr2WordMineRules.TYPING_LEVEL
	screen.word_sign.show_filled(screen.rules.current, screen.rules.typed if typing else screen.rules.current.tiles[tile_index].text)
	sending = false
	return true

func _type(step: Dictionary) -> bool:
	for letter in step.letters:
		screen.type_letter(letter)
		screen.head_list.start(_head_values(step))
		if not await screen.sequence.until(func(): return not screen.head_list.running):
			return false
	return true

func _head_values(step: Dictionary) -> Array:
	var level = screen.rules.level
	if step.has("main"):
		return Rr2WordMineScripts.MAIN_LISTS[level][step.main]
	if step.has("alternate"):
		return Rr2WordMineScripts.ALTERNATE_LISTS[level][step.alternate]
	var mouths = Rr2WordMineScripts.PAIR_MOUTHS[screen.rules.current.target_index]
	if step.has("mouth"):
		return [mouths[_given_half()]]
	return mouths.slice(2)

func _line(line: Variant, lines: Array) -> String:
	if line is int:
		return lines[line]
	var current = screen.rules.current
	match line:
		Rr2WordMineScripts.SIGN_LABEL_LINE:
			return screen.sign_line()
		Rr2WordMineScripts.COMPOUND_LINE:
			return screen.pair_line(current.target_index, Rr2WordMineScreen.COMPOUND_SOUND)
		Rr2WordMineScripts.GIVEN_HALF_LINE:
			return screen.pair_line(current.target_index, _given_half())
		Rr2WordMineScripts.ANSWER_LINE:
			return screen.answer_line(current.tiles[screen.rules.first_correct_tile()])
	return Rr2Assets.WORD_MINE_LESSON_OUTRO_SPEECH

func _given_half() -> int:
	return 1 if screen.rules.current.blank_first else 0

func _has_spoken() -> bool:
	var channel: TlcSoundChannel = screen.sound_channel()
	return not screen.head_list.running and not channel.is_playing()

func _clear() -> void:
	sending = false
	screen.stop_sound()
	screen.head_list.stop()
	screen.board.clear_effects()
	screen.board.set_scene_visible(true)
	screen.word_sign.set_visible(true)
	screen.board.set_selection(-1)

func _restore_prompt() -> void:
	screen.head_list.stop()
	screen.word_sign.show_prompt(screen.rules.current, screen.rules.typed)
	screen.board.set_head(Rr2Assets.SheetTrack.FIRST)
	screen.board.set_body(Rr2Assets.SheetTrack.FIRST)
	screen.board.set_selection(screen.rules.selected_tile)
