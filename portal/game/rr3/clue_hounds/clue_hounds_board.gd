class_name Rr3ClueHoundsBoard
extends RefCounted

const ACTOR_LAYER = 10
const EFFECT_PRIORITY = 4

var screen: Rr3ClueHoundsScreen = null
var root: Node2D = null
var overlay: Node2D = null
var paper: TlcInkRect = null
var story_text: Rr3ClueHoundsStoryText = null
var card: Rr3CelSprite = null
var sign_sprite: Rr3CelSprite = null
var sign_block: TlcTextBlock = null
var feedback_sprite: Rr3CelSprite = null
var feedback_block: TlcTextBlock = null
var praise_sprite: Rr3CelSprite = null
var mystery_holder: Node2D = null
var host_holder: Node2D = null
var buttons: Array[Rr3CelSprite] = []
var button_marks: Array[Rr3CelSprite] = []
var _button_frames: Array = [[], [], []]
var _sign_holder: Node2D = null
var _effect_key = ""

static func create(board_screen: Rr3ClueHoundsScreen) -> Rr3ClueHoundsBoard:
	var board = Rr3ClueHoundsBoard.new()
	board.screen = board_screen
	board._build()
	return board

func release() -> void:
	if root != null:
		root.get_parent().remove_child(root)
		root.free()
		root = null

func show_sentence(sentence: Rr3ClueHoundsSentence) -> void:
	hide_card()
	clear_sign()
	paper.visible = true
	story_text.show_sentence(sentence)

func clear_paper() -> void:
	paper.visible = false
	story_text.clear()
	clear_sign()
	hide_buttons()

func show_sign(text: String) -> void:
	_show_host_text(text, Rr3Assets.CLUE_HOUNDS_SIGN_CEL, Rr3Assets.CLUE_HOUNDS_SIGN_POSITION, Rr3Assets.CLUE_HOUNDS_SIGN_TEXT_RECT)

func show_question(text: String) -> void:
	_show_host_text(text, Rr3Assets.CLUE_HOUNDS_QUESTION_CEL, Rr3Assets.CLUE_HOUNDS_QUESTION_POSITION, Rr3Assets.CLUE_HOUNDS_QUESTION_TEXT_RECT)

func clear_sign() -> void:
	_free_node(sign_sprite)
	_free_node(sign_block)
	sign_sprite = null
	sign_block = null

func show_feedback(runs: Array[TlcTextBlock.Run]) -> void:
	clear_feedback()
	feedback_sprite = _bubble(overlay, Rr3Assets.CLUE_HOUNDS_FEEDBACK_CEL, Rr3Assets.CLUE_HOUNDS_FEEDBACK_POSITION)
	var box = Rr3Assets.CLUE_HOUNDS_FEEDBACK_TEXT_RECT
	feedback_block = _block(overlay, runs, box)
	feedback_block.place(box.position + Vector2i(0, maxi(0, (box.size.y - feedback_block.text_size().y) / 2)))

func show_praise(cel: int) -> void:
	clear_feedback()
	feedback_sprite = _bubble(overlay, Rr3Assets.CLUE_HOUNDS_FEEDBACK_CEL, Rr3Assets.CLUE_HOUNDS_FEEDBACK_POSITION)
	var box = Rr3Assets.CLUE_HOUNDS_FEEDBACK_TEXT_RECT
	praise_sprite = Rr3CelSprite.create(screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_PRAISE_WORDS), cel, box.position)
	praise_sprite.position = Vector2(box.position + (box.size - Vector2i(praise_sprite.region_rect.size)) / 2)
	overlay.add_child(praise_sprite)

func clear_feedback() -> void:
	_free_node(feedback_sprite)
	_free_node(feedback_block)
	_free_node(praise_sprite)
	feedback_sprite = null
	feedback_block = null
	praise_sprite = null

func feedback_runs(feedback: Rr3ClueHoundsRules.Feedback, part: int) -> Array[TlcTextBlock.Run]:
	var words = screen.words
	var rules = screen.rules
	var values: Array = []
	match feedback:
		Rr3ClueHoundsRules.Feedback.WRONG_FIRST:
			values = [words.clue_part_label(part)]
		Rr3ClueHoundsRules.Feedback.WRONG_SECOND:
			values = [words.clue_part_label(part), words.clue_part_meaning(part)]
		Rr3ClueHoundsRules.Feedback.REVEAL_PHRASE, Rr3ClueHoundsRules.Feedback.REVEAL_WORDS:
			values = [words.clue_part_label(part), rules.sentence.phrase_text(rules.target_group)]
		Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHER, Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHERS, Rr3ClueHoundsRules.Feedback.NEED_MANY:
			values = [rules.needed_words]
	return string_runs(Rr3Assets.CLUE_HOUNDS_FEEDBACK_STRINGS[feedback], values)

func string_runs(string_name: String, values: Array) -> Array[TlcTextBlock.Run]:
	var template = screen.words.ui_string(string_name).replace("%d", "%s")
	return Rr3TextRuns.build(template, values, Rr3Assets.CLUE_HOUNDS_TEXT_INK, true)

func show_card(step: int) -> void:
	var sheet = screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_NEW_STORY_CARD)
	if card == null:
		card = Rr3CelSprite.create(sheet, 0, Rr3Assets.CLUE_HOUNDS_CARD_POSITION)
		root.add_child(card)
		root.move_child(card, _sign_holder.get_index())
	var full: Rect2i = sheet.cel_regions[0]
	var height = full.size.y * step / Rr3Assets.CLUE_HOUNDS_CARD_RISE_TICKS
	card.region_rect = Rect2(full.position, Vector2(full.size.x, height))
	card.position = Vector2(Rr3Assets.CLUE_HOUNDS_CARD_POSITION + Vector2i(0, full.size.y - height))

func hide_card() -> void:
	_free_node(card)
	card = null

func play_sheet(sheet_key: String, track: int, sound_base: int) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(screen.stage.pack.sheet(sheet_key)))
	screen.add_actor(actor, ACTOR_LAYER)
	actor.screen_callback.connect(_on_sheet_sound.bind(sound_base))
	actor.play(track)
	return actor

func is_button_shown(button: int) -> bool:
	return buttons[button].visible and not _button_leaving(button)

func show_button(button: int) -> void:
	_button_frames[button].clear()
	_set_button_cel(button, Rr3Assets.CLUE_HOUNDS_BUTTON_APPEAR_CELS - 1)

func appear_button(button: int) -> void:
	_button_frames[button] = range(Rr3Assets.CLUE_HOUNDS_BUTTON_APPEAR_CELS)
	screen.play_effect(Rr3Assets.CLUE_HOUNDS_BUTTON_EFFECT)

func leave_button(button: int) -> void:
	press_button(button, false)
	var frames = range(Rr3Assets.CLUE_HOUNDS_BUTTON_APPEAR_CELS - 1, -1, -1)
	frames.append(-1)
	_button_frames[button] = frames
	screen.play_effect(Rr3Assets.CLUE_HOUNDS_BUTTON_EFFECT)

func press_button(button: int, pressed: bool) -> void:
	button_marks[button].visible = pressed and buttons[button].visible

func hide_buttons() -> void:
	for ii in buttons.size():
		_button_frames[ii].clear()
		buttons[ii].visible = false
		button_marks[ii].visible = false

func tick() -> void:
	for ii in buttons.size():
		if _button_frames[ii].is_empty():
			continue
		var step: int = _button_frames[ii].pop_front()
		if step < 0:
			buttons[ii].visible = false
		else:
			_set_button_cel(ii, step)

func _button_leaving(button: int) -> bool:
	return not _button_frames[button].is_empty() and _button_frames[button].back() < 0

func _set_button_cel(button: int, step: int) -> void:
	var sprite = buttons[button]
	sprite.show_cel(Rr3Assets.CLUE_HOUNDS_BUTTON_FIRST_CELS[button] + step)
	var box: Rect2i = Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[button]
	sprite.position = Vector2(box.position.x, box.end.y - sprite.region_rect.size.y)
	sprite.visible = true

func _build() -> void:
	root = Node2D.new()
	root.use_parent_material = true
	screen.stage.stamp_layer.add_child(root)
	var whole = Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE)
	_ink(root, whole, Rr3Assets.ACTIVITY_FRAME_FILL_INK)
	var room = screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_ROOM)
	root.add_child(Rr3CelSprite.create(room, 0, Rr3Assets.CLUE_HOUNDS_ROOM_POSITION))
	paper = _ink(root, Rr3Assets.CLUE_HOUNDS_PAPER_RECT, Rr3Assets.CLUE_HOUNDS_PAPER_INK)
	paper.visible = false
	story_text = Rr3ClueHoundsStoryText.create(screen, _holder())
	mystery_holder = _holder()
	_build_buttons(_holder())
	_sign_holder = _holder()
	host_holder = _holder()
	overlay = Node2D.new()
	overlay.use_parent_material = true
	screen.add_widget(overlay)

func _show_host_text(text: String, cel: int, point: Vector2i, box: Rect2i) -> void:
	clear_sign()
	sign_sprite = _bubble(_sign_holder, cel, point)
	sign_block = _block(_sign_holder, Rr3TextRuns.build(text, [], Rr3Assets.CLUE_HOUNDS_TEXT_INK, true), box)

func _build_buttons(holder: Node2D) -> void:
	var sheet = screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_BUTTONS)
	for ii in Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS.size():
		var point: Vector2i = Rr3Assets.CLUE_HOUNDS_BUTTON_RECTS[ii].position
		var sprite = Rr3CelSprite.create(sheet, Rr3Assets.CLUE_HOUNDS_BUTTON_FIRST_CELS[ii], point)
		var pressed_cel = Rr3Assets.CLUE_HOUNDS_BUTTON_FIRST_CELS[ii] + Rr3Assets.CLUE_HOUNDS_BUTTON_APPEAR_CELS
		var pressed = Rr3CelSprite.create(sheet, pressed_cel, point + Rr3Assets.CLUE_HOUNDS_PRESSED_OFFSET)
		sprite.visible = false
		pressed.visible = false
		holder.add_child(sprite)
		holder.add_child(pressed)
		buttons.append(sprite)
		button_marks.append(pressed)

func _holder() -> Node2D:
	var holder = Node2D.new()
	holder.use_parent_material = true
	root.add_child(holder)
	return holder

func _ink(holder: Node2D, box: Rect2i, ink: int) -> TlcInkRect:
	var rect = TlcInkRect.create(box, ink, true)
	rect.use_parent_material = true
	holder.add_child(rect)
	return rect

func _bubble(holder: Node2D, cel: int, point: Vector2i) -> Rr3CelSprite:
	var sprite = Rr3CelSprite.create(screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_BUBBLES), cel, point)
	holder.add_child(sprite)
	return sprite

func _block(holder: Node2D, runs: Array[TlcTextBlock.Run], box: Rect2i) -> TlcTextBlock:
	var block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, box.size.x, box.position)
	block.use_parent_material = true
	holder.add_child(block)
	return block

func _free_node(node: Node) -> void:
	if node != null:
		node.get_parent().remove_child(node)
		node.free()

func _on_sheet_sound(code: int, event: TlcAnimationEvent, sound_base: int) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START or screen.voices.speaking:
		return
	_effect_key = screen.module.bank_sound(Rr3Assets.CLUE_HOUNDS_BOARD_BANK, event.offset_x + sound_base)
	if _effect_key != "":
		channel.play(_effect_key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
