class_name Rr3SneakPeekBoard
extends Node2D

var screen: Rr3SneakPeekScreen = null
var story_fill: TlcInkRect = null
var highlight: TlcInkRect = null
var reveal_fill: TlcInkRect = null
var choice_blocks: Array[TlcTextBlock] = []
var choice_regions: Array[Rect2i] = []
var plate: Rr3CelSprite = null
var plate_block: TlcTextBlock = null
var bubble: Rr3CelSprite = null
var bubble_block: TlcTextBlock = null
var card: Rr3CelSprite = null
var host_holder: Node2D = null
var page_block: TlcTextBlock = null
var cartoon_background: Rr3CelSprite = null
var _cartoon_holder: Node2D = null
var _effect_key = ""
var _choice_holder: Node2D = null
var _plate_holder: Node2D = null
var _bubble_holder: Node2D = null

static func create(board_screen: Rr3SneakPeekScreen) -> Rr3SneakPeekBoard:
	var board = Rr3SneakPeekBoard.new()
	board.screen = board_screen
	board.use_parent_material = true
	board._build()
	return board

func show_choices(choices: Array, focus: int) -> void:
	clear_story()
	story_fill.visible = true
	var top = Rr3Assets.SNEAK_PEEK_CHOICE_ORIGIN.y
	var half_line = screen.stage.pack.font(Rr3Assets.FONT).line_height() / 2
	for choice in choices:
		var box = Rect2i(Rr3Assets.SNEAK_PEEK_CHOICE_ORIGIN.x, top, Rr3Assets.SNEAK_PEEK_CHOICE_WIDTH, 0)
		var block = _block(_choice_holder, _runs(choice.text, Rr3Assets.SNEAK_PEEK_CHOICE_INK, false), box)
		box.size.y = block.text_size().y
		choice_blocks.append(block)
		choice_regions.append(box)
		top += box.size.y + half_line
	show_focus(focus)

func show_focus(position_index: int) -> void:
	highlight.visible = true
	highlight.place(highlight_rect(position_index))
	for ii in choice_blocks.size():
		_ink_block(ii, Rr3Assets.SNEAK_PEEK_HIGHLIGHT_INKS[1] if ii == position_index else Rr3Assets.SNEAK_PEEK_CHOICE_INK)

func highlight_rect(position_index: int) -> Rect2i:
	var region = choice_regions[position_index]
	return Rect2i(Rr3Assets.SNEAK_PEEK_HIGHLIGHT_LEFT, region.position.y, Rr3Assets.SNEAK_PEEK_HIGHLIGHT_WIDTH, region.size.y + Rr3Assets.SNEAK_PEEK_HIGHLIGHT_MARGIN)

func show_reveal(position_index: int) -> void:
	highlight.visible = false
	for ii in choice_blocks.size():
		_ink_block(ii, Rr3Assets.SNEAK_PEEK_CHOICE_INK)
	reveal_fill.visible = true
	reveal_fill.place(highlight_rect(position_index))
	_ink_block(position_index, Rr3Assets.SNEAK_PEEK_REVEAL_TEXT_INK)

func release() -> void:
	get_parent().remove_child(self)
	queue_free()

func show_story_page(text: String) -> void:
	clear_story()
	story_fill.visible = true
	var box = Rect2i(Rr3Assets.SNEAK_PEEK_CHOICE_ORIGIN, Vector2i(Rr3Assets.SNEAK_PEEK_CHOICE_WIDTH, 0))
	page_block = _block(_choice_holder, _runs(text, Rr3Assets.SNEAK_PEEK_PAGE_INK, false), box)

func show_cartoon(background_key: String) -> void:
	clear_story()
	clear_cartoon()
	for layer in [[Rr3Assets.SNEAK_PEEK_STORY_RECT, Rr3Assets.SNEAK_PEEK_CARTOON_FILL_INK], [Rr3Assets.SNEAK_PEEK_CARTOON_SCREEN_RECT, Rr3Assets.SNEAK_PEEK_CARTOON_SCREEN_INK]]:
		_cartoon_holder.add_child(TlcInkRect.create(layer[0], layer[1], true))
	cartoon_background = Rr3CelSprite.create(screen.stage.pack.sheet(background_key), 0, Rr3Assets.SNEAK_PEEK_CARTOON_POSITION)
	_cartoon_holder.add_child(cartoon_background)

func clear_cartoon() -> void:
	cartoon_background = null
	for child in _cartoon_holder.get_children():
		_free_node(child)

func play_sheet(sheet_key: String, sound_base: int) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(screen.stage.pack.sheet(sheet_key)))
	screen.add_actor(actor, 0)
	actor.screen_callback.connect(_on_sheet_sound.bind(sound_base))
	actor.play(Rr3Assets.SheetTrack.FIRST)
	return actor

func clear_story() -> void:
	for block in choice_blocks:
		_free_node(block)
	choice_blocks.clear()
	choice_regions.clear()
	_free_node(page_block)
	page_block = null
	story_fill.visible = false
	highlight.visible = false
	reveal_fill.visible = false

func show_plate(text: String) -> void:
	clear_plate()
	plate.visible = true
	plate_block = _centered_block(_plate_holder, text, Rr3Assets.SNEAK_PEEK_PLATE_TEXT_RECT)

func clear_plate() -> void:
	plate.visible = false
	_free_node(plate_block)
	plate_block = null

func show_bubble(text: String) -> void:
	clear_bubble()
	bubble.visible = true
	bubble_block = _centered_block(_bubble_holder, text, Rr3Assets.SNEAK_PEEK_BUBBLE_TEXT_RECT)

func clear_bubble() -> void:
	bubble.visible = false
	_free_node(bubble_block)
	bubble_block = null

func show_card(step: int) -> void:
	var sheet = screen.stage.pack.sheet(Rr3Assets.SNEAK_PEEK_NEW_STORY_CARD)
	if card == null:
		card = Rr3CelSprite.create(sheet, 0, Rr3Assets.SNEAK_PEEK_CARD_POSITION)
		add_child(card)
	var full: Rect2i = sheet.cel_regions[0]
	var bottom = Rr3Assets.SNEAK_PEEK_STORY_RECT.end.y
	var travel = bottom - Rr3Assets.SNEAK_PEEK_CARD_POSITION.y
	var top = bottom - travel * step / Rr3Assets.SNEAK_PEEK_CARD_RISE_TICKS
	card.region_rect = Rect2(full.position, Vector2(full.size.x, mini(full.size.y, bottom - top)))
	card.position = Vector2(Rr3Assets.SNEAK_PEEK_CARD_POSITION.x, top)

func hide_card() -> void:
	_free_node(card)
	card = null

func _build() -> void:
	var board_picture = screen.stage.pack.sheet(Rr3Assets.SNEAK_PEEK_BOARD)
	add_child(Rr3CelSprite.create(board_picture, 0, Rr3Assets.SNEAK_PEEK_BOARD_POSITION))
	story_fill = _ink(Rr3Assets.SNEAK_PEEK_STORY_RECT, Rr3Assets.SNEAK_PEEK_STORY_FILL_INK)
	highlight = _ink(Rr3Assets.SNEAK_PEEK_STORY_RECT, Rr3Assets.SNEAK_PEEK_HIGHLIGHT_INKS[0])
	reveal_fill = _ink(Rr3Assets.SNEAK_PEEK_STORY_RECT, Rr3Assets.SNEAK_PEEK_REVEAL_FILL_INK)
	_choice_holder = _holder()
	_plate_holder = _holder()
	var plates = screen.stage.pack.sheet(Rr3Assets.SNEAK_PEEK_PLATES)
	plate = _cel(_plate_holder, plates, Rr3Assets.SNEAK_PEEK_PLATE_CEL, Rr3Assets.SNEAK_PEEK_PLATE_POSITION)
	_cartoon_holder = _holder()
	host_holder = _holder()
	_bubble_holder = _holder()
	bubble = _cel(_bubble_holder, plates, Rr3Assets.SNEAK_PEEK_BUBBLE_CEL, Rr3Assets.SNEAK_PEEK_BUBBLE_POSITION)

func _on_sheet_sound(code: int, event: TlcAnimationEvent, sound_base: int) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	_effect_key = screen.module.bank_sound(Rr3Assets.SNEAK_PEEK_BOARD_BANK, event.offset_x + sound_base)
	if _effect_key != "":
		channel.play(_effect_key, Rr3SneakPeekScreen.EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _runs(text: String, ink: int, centered: bool) -> Array[TlcTextBlock.Run]:
	return Rr3TextRuns.build(text.replace("\r\n", "\n").replace("\r", "\n").strip_edges(), [], ink, centered)

func _ink_block(position_index: int, ink: int) -> void:
	var block = choice_blocks[position_index]
	for run in block.runs:
		run.ink = ink
	block.refresh()

func _centered_block(holder: Node2D, text: String, box: Rect2i) -> TlcTextBlock:
	var block = _block(holder, _runs(text, Rr3Assets.SNEAK_PEEK_TEXT_INK, true), box)
	block.place(box.position + Vector2i(0, maxi(0, box.size.y - block.text_size().y) / 2))
	return block

func _block(holder: Node2D, runs: Array[TlcTextBlock.Run], box: Rect2i) -> TlcTextBlock:
	var block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, box.size.x, box.position)
	block.use_parent_material = true
	holder.add_child(block)
	return block

func _holder() -> Node2D:
	var holder = Node2D.new()
	holder.use_parent_material = true
	add_child(holder)
	return holder

func _ink(box: Rect2i, ink: int) -> TlcInkRect:
	var rect = TlcInkRect.create(box, ink, true)
	rect.visible = false
	add_child(rect)
	return rect

func _cel(holder: Node2D, sheet: TlcAnimationSheet, cel_index: int, point: Vector2i) -> Rr3CelSprite:
	var sprite = Rr3CelSprite.create(sheet, cel_index, point)
	sprite.visible = false
	holder.add_child(sprite)
	return sprite

func _free_node(node: Node) -> void:
	if node != null:
		node.get_parent().remove_child(node)
		node.free()
