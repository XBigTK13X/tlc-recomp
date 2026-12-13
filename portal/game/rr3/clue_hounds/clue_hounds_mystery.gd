class_name Rr3ClueHoundsMystery
extends RefCounted

enum View { NONE, REREAD, PICTURES }
enum Request { NONE, DONE, STORY }

const PICTURE_SPOT_PREFIX = "picture"
const STORY_SPOT = "story"

var screen: Rr3ClueHoundsScreen = null
var view: View = View.NONE
var focus = 0
var caption_variant = 0
var praise = 0
var story_block: TlcTextBlock = null
var caption_block: TlcTextBlock = null
var pictures: Array[Rr3CelSprite] = []
var outlines: Array[TlcInkRect] = []
var _request: Request = Request.NONE

static func create(mystery_screen: Rr3ClueHoundsScreen) -> Rr3ClueHoundsMystery:
	var mystery = Rr3ClueHoundsMystery.new()
	mystery.screen = mystery_screen
	return mystery

func is_open() -> bool:
	return view != View.NONE

func run_earned() -> bool:
	screen.phase = Rr3ClueHoundsScreen.Phase.BUSY
	if not await _award():
		return false
	return await _run_mystery()

func on_hotspot(spot_name: String) -> void:
	if spot_name == Rr3ClueHoundsScreen.DONE_SPOT:
		_ask(Request.DONE)
	elif spot_name == Rr3ClueHoundsScreen.SPEAKER_SPOT:
		_read()
	elif spot_name == STORY_SPOT:
		_ask(Request.STORY)
	elif spot_name.begins_with(PICTURE_SPOT_PREFIX):
		screen.play_effect(Rr3Assets.CLUE_HOUNDS_PRESS_EFFECT)
		_focus_on(spot_name.trim_prefix(PICTURE_SPOT_PREFIX).to_int())

func on_key(keycode: Key) -> void:
	var is_enter = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if view == View.REREAD:
		if is_enter:
			_ask(Request.DONE)
	elif is_enter:
		_ask(Request.STORY if focus == pictures.size() else Request.DONE)
	elif keycode == KEY_LEFT:
		_focus_on(posmod(focus - 1, pictures.size() + 1))
	elif keycode == KEY_RIGHT:
		_focus_on(posmod(focus + 1, pictures.size() + 1))

func show_focus() -> void:
	var board = screen.board
	board.press_button(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON, screen.reading_clip != "")
	board.press_button(Rr3Assets.CLUE_HOUNDS_STORY_BUTTON, view == View.PICTURES and focus == pictures.size())

func _ask(request: Request) -> void:
	_request = request
	screen.phase = Rr3ClueHoundsScreen.Phase.BUSY

func _read() -> void:
	if not screen.module.session.voice_enabled():
		return
	var clips: Array[String] = []
	if view == View.REREAD:
		for ii in Rr3ClueHoundsRules.SENTENCE_COUNT:
			clips.append(Rr3Assets.clue_sentence_voice(screen.rules.level, screen.rules.story_index, ii))
	elif focus < pictures.size():
		clips.append(Rr3Assets.clue_caption_voice(screen.rules.picture_order[focus], caption_variant))
	if not clips.is_empty():
		screen.read_clips(clips)

func _award() -> bool:
	var module = screen.module
	var session = module.session
	var activity = screen.options_screen_name()
	var profile_name = session.active_profile
	session.set_finished(profile_name, activity, true)
	session.set_story(profile_name, activity, {"text_id": screen.rules.text_id})
	var rounds = screen.stored_rounds() + 1
	session.set_round_count(profile_name, activity, rounds)
	session.save()
	screen.board.clear_paper()
	var award = Rr3ActivityAward.create(screen, screen.frame, Rr3Assets.CLUE_HOUNDS_BOARD_BANK,
		func(sheet_key, sound_base): return screen.board.play_sheet(sheet_key, Rr3Assets.SheetTrack.FIRST, sound_base))
	if not await award.run(rounds):
		return false
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.STORY):
		return await screen.sequence.until(screen.is_top_screen)
	return true

func _run_mystery() -> bool:
	screen.rules.start_mystery()
	caption_variant = screen.rules.pick_caption_variant()
	focus = 0
	if not await _reread():
		return false
	_show_pictures(true)
	var story: Dictionary = screen.words.clue_stories(screen.rules.level)[screen.rules.story_index]
	var question_voice = Rr3Assets.clue_question_voice(screen.rules.level, screen.rules.story_index)
	if not await screen.hosts.ask(question_voice, story.question, true):
		return false
	screen.frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_MYSTERY)
	while true:
		if not await _wait_for_request():
			return false
		screen.play_effect(Rr3Assets.CLUE_HOUNDS_PRESS_EFFECT)
		if _request == Request.STORY:
			_clear_view()
			if not await _reread():
				return false
			_show_pictures(false)
			screen.board.show_question(story.question)
			screen.frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_MYSTERY)
			continue
		var outcome = screen.rules.choose_picture(focus if focus < pictures.size() else -1)
		if outcome == Rr3ClueHoundsRules.MysteryOutcome.CORRECT:
			return await _solve()
		if outcome == Rr3ClueHoundsRules.MysteryOutcome.ANSWERED:
			return await _give_answer(story)
		var missed = outcome == Rr3ClueHoundsRules.MysteryOutcome.NO_PICTURE
		var string_name = Rr3Assets.CLUE_HOUNDS_NO_PICTURE_STRING if missed else Rr3Assets.CLUE_HOUNDS_TRY_AGAIN_STRING
		var sound_id = Rr3Assets.CLUE_HOUNDS_NO_PICTURE_VOICE_ID if missed else Rr3Assets.CLUE_HOUNDS_TRY_AGAIN_VOICE_ID
		var clips: Array[String] = [Rr3Assets.clue_feedback_voice(sound_id)]
		if not await _respond(screen.board.string_runs(string_name, []), clips, Rr3Assets.ACTIVITY_PROMPT_TRY_AGAIN):
			return false
		screen.frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_MYSTERY)
	return false

func _solve() -> bool:
	screen.board.clear_sign()
	praise = screen.rules.pick_praise()
	var clips: Array[String] = [Rr3Assets.clue_feedback_voice(Rr3Assets.CLUE_HOUNDS_PRAISE_VOICE_IDS[praise])]
	var none: Array[TlcTextBlock.Run] = []
	if not await _respond(none, clips, Rr3Assets.ACTIVITY_PROMPT_GO_ON, praise):
		return false
	return await _close()

func _give_answer(story: Dictionary) -> bool:
	var answer: int = story.pictures[0]
	var clips: Array[String] = [Rr3Assets.clue_feedback_voice(Rr3Assets.CLUE_HOUNDS_ANSWER_LINE_VOICE_ID), Rr3Assets.clue_answer_voice(answer)]
	var runs = screen.board.string_runs(Rr3Assets.CLUE_HOUNDS_ANSWER_STRING, [story.answer_name])
	if not await _respond(runs, clips, Rr3Assets.ACTIVITY_PROMPT_GO_ON):
		return false
	return await _close()

func _respond(runs: Array[TlcTextBlock.Run], clips: Array[String], prompt: int, praise_cel: int = -1) -> bool:
	if not await screen.hosts.answer(runs, clips, praise_cel):
		return false
	screen.frame.show_prompt(prompt)
	screen.phase = Rr3ClueHoundsScreen.Phase.FEEDBACK
	if not await screen.sequence.until(func(): return screen.phase != Rr3ClueHoundsScreen.Phase.FEEDBACK):
		return false
	return await screen.hosts.dismiss()

func _close() -> bool:
	var shown = range(Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS.size()).filter(func(button): return screen.board.is_button_shown(button))
	_clear_view()
	view = View.NONE
	for button in shown:
		screen.board.show_button(button)
		screen.board.leave_button(button)
	return await screen.sequence.wait_ticks(Rr3Assets.CLUE_HOUNDS_BUTTON_APPEAR_CELS + 1)

func _wait_for_request() -> bool:
	_request = Request.NONE
	show_focus()
	screen.phase = Rr3ClueHoundsScreen.Phase.WAITING
	return await screen.sequence.until(func(): return _request != Request.NONE)

func _reread() -> bool:
	view = View.REREAD
	screen.phase = Rr3ClueHoundsScreen.Phase.BUSY
	_show_story()
	_add_button(Rr3Assets.CLUE_HOUNDS_DONE_BUTTON, Rr3ClueHoundsScreen.DONE_SPOT, false)
	_add_speaker(false)
	screen.frame.show_prompt(Rr3Assets.CLUE_HOUNDS_PROMPT_REREAD)
	if not await screen.sequence.wait_ticks(Rr3Assets.CLUE_HOUNDS_REREAD_GAP_TICKS):
		return false
	if not await _wait_for_request():
		return false
	screen.play_effect(Rr3Assets.CLUE_HOUNDS_PRESS_EFFECT)
	_clear_view()
	return await screen.sequence.wait_ticks(Rr3Assets.CLUE_HOUNDS_REREAD_GAP_TICKS)

func _show_story() -> void:
	var board = screen.board
	board.paper.visible = true
	var story: Dictionary = screen.words.clue_stories(screen.rules.level)[screen.rules.story_index]
	var sentences: Array = story.sentences.map(func(sentence):
		return " ".join(sentence.map(func(word): return word.text + word.tail)))
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(" ".join(sentences), Rr3Assets.CLUE_HOUNDS_STORY_TEXT_INK)]
	story_block = _block(runs, Rr3Assets.CLUE_HOUNDS_STORY_TEXT_POSITION, Rr3Assets.CLUE_HOUNDS_STORY_TEXT_WIDTH)

func _show_pictures(animated: bool) -> void:
	view = View.PICTURES
	screen.board.paper.visible = true
	for ii in screen.rules.picture_order.size():
		var sheet = screen.stage.pack.sheet(Rr3Assets.clue_picture_sheet(screen.rules.picture_order[ii]))
		var box: Rect2i = Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS[ii]
		var sprite = Rr3CelSprite.create(sheet, 0, box.position)
		screen.board.mystery_holder.add_child(sprite)
		pictures.append(sprite)
		screen.hotspots.add_rect(PICTURE_SPOT_PREFIX + str(ii), box)
	_add_button(Rr3Assets.CLUE_HOUNDS_DONE_BUTTON, Rr3ClueHoundsScreen.DONE_SPOT, animated)
	_add_button(Rr3Assets.CLUE_HOUNDS_STORY_BUTTON, STORY_SPOT, animated)
	_add_speaker(animated)
	_show_tab()

func _add_speaker(animated: bool) -> void:
	if screen.module.session.voice_enabled():
		_add_button(Rr3Assets.CLUE_HOUNDS_SPEAKER_BUTTON, Rr3ClueHoundsScreen.SPEAKER_SPOT, animated)

func _add_button(button: int, spot_name: String, animated: bool) -> void:
	if animated:
		screen.board.appear_button(button)
	else:
		screen.board.show_button(button)
	screen.hotspots.add_rect(spot_name, Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[button])

func _focus_on(item: int) -> void:
	focus = item
	_show_tab()
	show_focus()

func _show_tab() -> void:
	_free_nodes(outlines)
	if caption_block != null:
		_free_node(caption_block)
		caption_block = null
	var caption: Rect2i = Rr3Assets.CLUE_HOUNDS_CAPTION_RECT
	var thickness = Rr3Assets.CLUE_HOUNDS_FOCUS_THICKNESS
	var first: Rect2i = Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS[0]
	for ii in range(1, pictures.size()):
		if ii != focus and ii - 1 != focus:
			_line(Rect2i(first.position.x + Rr3Assets.CLUE_HOUNDS_PICTURE_SPACING * ii, first.position.y, 1, first.size.y))
	if focus >= pictures.size():
		return
	var box: Rect2i = Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS[focus]
	_line(Rect2i(box.position.x, box.position.y, box.size.x, thickness))
	_line(Rect2i(box.position.x, box.position.y, thickness, caption.position.y - box.position.y))
	_line(Rect2i(box.end.x - thickness, box.position.y, thickness, caption.position.y - box.position.y))
	_line(Rect2i(caption.position.x - thickness, caption.position.y, maxi(thickness, box.position.x - caption.position.x + 2 * thickness), thickness))
	_line(Rect2i(box.end.x - thickness, caption.position.y, maxi(thickness, caption.end.x - box.end.x + 2 * thickness), thickness))
	_line(Rect2i(caption.position.x - thickness, caption.position.y, thickness, caption.size.y))
	_line(Rect2i(caption.end.x, caption.position.y, thickness, caption.size.y))
	_line(Rect2i(caption.position.x - thickness, caption.end.y, caption.size.x + 2 * thickness, thickness))
	var text = screen.words.clue_mystery_caption(screen.rules.picture_order[focus])
	var runs = Rr3TextRuns.build(text, [], Rr3Assets.CLUE_HOUNDS_TEXT_INK, false)
	caption_block = _block(runs, Rr3Assets.CLUE_HOUNDS_CAPTION_POSITION, caption.size.x)

func _line(box: Rect2i) -> void:
	var line = TlcInkRect.create(box, Rr3Assets.CLUE_HOUNDS_FOCUS_INK, true)
	line.use_parent_material = true
	screen.board.mystery_holder.add_child(line)
	outlines.append(line)

func _block(runs: Array[TlcTextBlock.Run], point: Vector2i, width: int) -> TlcTextBlock:
	var block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, width, point)
	block.use_parent_material = true
	screen.board.mystery_holder.add_child(block)
	return block

func _clear_view() -> void:
	if story_block != null:
		_free_node(story_block)
		story_block = null
	if caption_block != null:
		_free_node(caption_block)
		caption_block = null
	_free_nodes(outlines)
	_free_nodes(pictures)
	for ii in Rr3Assets.CLUE_HOUNDS_PICTURE_RECTS.size():
		screen.hotspots.remove(PICTURE_SPOT_PREFIX + str(ii))
	for spot_name in [Rr3ClueHoundsScreen.DONE_SPOT, Rr3ClueHoundsScreen.SPEAKER_SPOT, STORY_SPOT]:
		screen.hotspots.remove(spot_name)
	screen.board.hide_buttons()
	screen.board.clear_sign()
	screen.board.paper.visible = false

func _free_node(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()

func _free_nodes(nodes: Array) -> void:
	for node in nodes:
		_free_node(node)
	nodes.clear()
