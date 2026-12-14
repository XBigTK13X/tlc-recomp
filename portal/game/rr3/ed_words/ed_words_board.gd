class_name Rr3EdWordsBoard
extends Node2D

const BYTES_PER_PIXEL = 2
const NO_FOCUS = -1

var screen: Rr3EdWordsScreen = null
var story_block: TlcTextBlock = null
var blank_fill: TlcInkRect = null
var button_sprites: Array[Rr3CelSprite] = []
var row_fills: Array[TlcInkRect] = []
var row_blocks: Array[TlcTextBlock] = []
var label_block: TlcTextBlock = null
var highlight: Sprite2D = null
var bubble: Rr3CelSprite = null
var bubble_block: TlcTextBlock = null
var praise_word: Rr3CelSprite = null
var _effect_key = ""
var scroll_bar: TlcScrollBar = null
var field: TlcTextField = null
var scroll_pixels = 0
var line_count = 0
var focused = NO_FOCUS
var _story_holder: Node2D = null
var _panel_holder: Node2D = null
var _bubble_holder: Node2D = null
var _blank_top = 0

static func create(board_screen: Rr3EdWordsScreen) -> Rr3EdWordsBoard:
	var board = Rr3EdWordsBoard.new()
	board.screen = board_screen
	board.use_parent_material = true
	board._build()
	return board

func release() -> void:
	close_field()
	get_parent().remove_child(self)
	queue_free()

func show_story(segments: Array, mark_blank: bool) -> void:
	_free_node(story_block)
	var runs: Array[TlcTextBlock.Run] = []
	for segment in segments:
		var ink = Rr3Assets.ED_WORDS_PHRASE_INK_IN_STORY if segment.kind == Rr3EdWordsRules.Segment.PHRASE else Rr3Assets.ED_WORDS_STORY_INK
		runs.append(TlcTextBlock.text_run(segment.text, ink))
	story_block = _block(_story_holder, runs, Rr3Assets.ED_WORDS_STORY_WIDTH, Rr3Assets.ED_WORDS_STORY_TEXT_ORIGIN)
	line_count = story_block.line_count()
	blank_fill.visible = false
	var scroll = 0
	if mark_blank:
		var blank = blank_rect(segments)
		if blank.size.x > 0:
			_blank_top = blank.position.y
			var hidden = maxi(0, line_count * story_block.line_advance() - Rr3Assets.ED_WORDS_STORY_VISIBLE_HEIGHT)
			scroll = clampi(_blank_top - Rr3Assets.ED_WORDS_BLANK_SCROLL_MARGIN, 0, hidden)
			var origin = Rr3Assets.ED_WORDS_STORY_TEXT_ORIGIN
			blank_fill.place(Rect2i(origin.x + blank.position.x, origin.y + _blank_top - scroll, blank.size.x, blank.size.y))
			blank_fill.visible = true
	_scroll_to(scroll)

func blank_rect(segments: Array) -> Rect2i:
	var before = ""
	for ii in segments.size():
		if segments[ii].kind != Rr3EdWordsRules.Segment.BLANK:
			before += segments[ii].text
			continue
		var tail = ""
		if ii + 1 < segments.size() and segments[ii + 1].kind == Rr3EdWordsRules.Segment.TEXT:
			tail = segments[ii + 1].text.replace("\r", " ").replace("\n", " ").get_slice(" ", 0)
		var font = screen.stage.pack.font(Rr3Assets.FONT)
		var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(before + segments[ii].text + tail, Rr3Assets.ED_WORDS_STORY_INK)]
		var measured = TlcTextBlock.create(font, runs, Rr3Assets.ED_WORDS_STORY_WIDTH, Vector2i.ZERO)
		var pen = measured.end_pen()
		var advance = measured.line_advance()
		var line = (pen.y - measured.baseline_offset) / advance
		measured.free()
		var left = pen.x - font.measure(segments[ii].text + tail)
		return Rect2i(left, line * advance, font.measure(segments[ii].text) + 1, advance)
	return Rect2i()

func show_page(segments: Array) -> void:
	show_story(segments, false)
	clear_panel()
	_panel_ink(Rr3Assets.ED_WORDS_PART_PANEL_RECT, Rr3Assets.ED_WORDS_PART_PANEL_INK)
	button_sprites.append(_button(Rr3Assets.ED_WORDS_DONE_CEL, Rr3Assets.ED_WORDS_DONE_RECT))
	scroll_bar.set_range(maxi(0, line_count - Rr3Assets.ED_WORDS_SCROLL_PAGE))
	scroll_bar.set_value(0)
	scroll_bar.visible = true

func scroll_line(row: int) -> void:
	scroll_bar.set_value(row)
	_scroll_to(scroll_bar.value * story_block.line_advance())

func hide_scroll_bar() -> void:
	scroll_bar.cancel()
	scroll_bar.visible = false

func show_parts(parts: Array) -> void:
	clear_panel()
	_panel_ink(Rr3Assets.ED_WORDS_PART_PANEL_RECT, Rr3Assets.ED_WORDS_PART_PANEL_INK)
	for ii in parts.size():
		button_sprites.append(_button(parts[ii], Rr3Assets.ED_WORDS_PART_BUTTON_RECTS[ii]))

func show_button_focus(position_index: int) -> void:
	focused = position_index
	_show_highlight(button_sprites[position_index])

func press_done() -> void:
	_show_highlight(button_sprites[0])

func show_phrases(box_label: String, rows: Array) -> void:
	clear_panel()
	_panel_ink(Rr3Assets.ED_WORDS_PART_PANEL_RECT, Rr3Assets.ED_WORDS_PHRASE_PANEL_INK)
	var box = Rr3Assets.ED_WORDS_LABEL_BOX_RECT
	_panel_ink(box, Rr3Assets.ED_WORDS_LABEL_BOX_INK)
	_panel_ink(Rect2i(Rr3Assets.ED_WORDS_LABEL_LINE_X, box.position.y, 1, box.size.y), Rr3Assets.ED_WORDS_DIVIDER_INK)
	label_block = _centered_block(_panel_holder, box_label, box, Rr3Assets.ED_WORDS_STORY_INK)
	for ii in rows.size():
		var row: Rect2i = Rr3Assets.ED_WORDS_PHRASE_ROW_RECTS[ii]
		row_fills.append(_panel_ink(row, Rr3Assets.ED_WORDS_PHRASE_INK))
		row_blocks.append(_block(_panel_holder, _runs(rows[ii], Rr3Assets.ED_WORDS_STORY_INK, false), row.size.x, row.position))

func show_row_focus(row: int) -> void:
	focused = row
	for ii in row_blocks.size():
		var fill = Rr3Assets.ED_WORDS_PHRASE_INK
		var ink = Rr3Assets.ED_WORDS_STORY_INK
		if ii == row:
			fill = Rr3Assets.ED_WORDS_HIGHLIGHT_REMAP[fill]
			ink = Rr3Assets.ED_WORDS_HIGHLIGHT_REMAP[ink]
		row_fills[ii].ink = fill
		row_fills[ii].refresh()
		for run in row_blocks[ii].runs:
			run.ink = ink
		row_blocks[ii].refresh()

func open_field(row: int) -> TlcTextField:
	var box: Rect2i = Rr3Assets.ED_WORDS_PHRASE_ROW_RECTS[row]
	row_fills[row].ink = Rr3Assets.ED_WORDS_PHRASE_PANEL_INK
	row_fills[row].refresh()
	row_blocks[row].visible = false
	var font = screen.stage.pack.font(Rr3Assets.FONT)
	var point = box.position + Vector2i(0, font.ascent())
	field = TlcTextField.create_field(font, Rr3Assets.ED_WORDS_PHRASE_INK, point, Rr3EdWordsRules.TYPED_LIMIT, Rr3Assets.ED_WORDS_ENTRY_WIDTH)
	field.use_parent_material = true
	field.caret.use_parent_material = true
	_panel_holder.add_child(field)
	return field

func close_field() -> void:
	if field != null:
		field.close_keyboard()

func clear_panel() -> void:
	close_field()
	field = null
	highlight = null
	label_block = null
	focused = NO_FOCUS
	button_sprites.clear()
	row_fills.clear()
	row_blocks.clear()
	for child in _panel_holder.get_children():
		_free_node(child)

func show_bubble(text: String) -> void:
	clear_bubble()
	bubble.visible = true
	bubble_block = _centered_block(_bubble_holder, text, Rr3Assets.ED_WORDS_BUBBLE_TEXT_RECT, Rr3Assets.ED_WORDS_BUBBLE_INK)

func show_praise(word: int) -> void:
	clear_bubble()
	bubble.visible = true
	var sheet = screen.stage.pack.sheet(Rr3Assets.ED_WORDS_PRAISE_WORDS)
	var box = Rr3Assets.ED_WORDS_BUBBLE_TEXT_RECT
	praise_word = Rr3CelSprite.create(sheet, word, box.position + (box.size - sheet.cel_size(word)) / 2)
	_bubble_holder.add_child(praise_word)

func play_sheet(sheet_key: String, sound_base: int) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(screen.stage.pack.sheet(sheet_key)))
	screen.add_actor(actor, 0)
	actor.screen_callback.connect(_on_sheet_sound.bind(sound_base))
	actor.play(Rr3Assets.SheetTrack.FIRST)
	return actor

func _on_sheet_sound(code: int, event: TlcAnimationEvent, sound_base: int) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	_effect_key = screen.module.bank_sound(Rr3Assets.ED_WORDS_BOARD_BANK, event.offset_x + sound_base)
	if _effect_key != "":
		channel.play(_effect_key, Rr3EdWordsScreen.EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func clear_bubble() -> void:
	bubble.visible = false
	_free_node(praise_word)
	praise_word = null
	_free_node(bubble_block)
	bubble_block = null

func _build() -> void:
	add_child(TlcInkRect.create(Rr3Assets.ED_WORDS_STORY_RECT, Rr3Assets.ED_WORDS_STORY_FILL_INK, true))
	blank_fill = TlcInkRect.create(Rr3Assets.ED_WORDS_STORY_RECT, Rr3Assets.ED_WORDS_BLANK_FILL_INK, true)
	blank_fill.visible = false
	add_child(blank_fill)
	_story_holder = _holder()
	add_child(TlcInkRect.create(Rr3Assets.ED_WORDS_DIVIDER_RECT, Rr3Assets.ED_WORDS_DIVIDER_INK, true))
	_panel_holder = _holder()
	scroll_bar = TlcScrollBar.create(Rr3Assets.ED_WORDS_SCROLL_BAR_RECT, Rr3Assets.ED_WORDS_SCROLL_INK, Rr3Assets.ED_WORDS_SCROLL_TRACK_INK, Rr3Assets.ED_WORDS_SCROLL_DISABLED_INK, Rr3Assets.ED_WORDS_SCROLL_PAGE)
	scroll_bar.visible = false
	add_child(scroll_bar)
	_bubble_holder = _holder()
	bubble = Rr3CelSprite.create(screen.stage.pack.sheet(Rr3Assets.ED_WORDS_BUBBLE), 0, Rr3Assets.ED_WORDS_BUBBLE_POSITION)
	bubble.visible = false
	_bubble_holder.add_child(bubble)

func _scroll_to(pixels: int) -> void:
	scroll_pixels = pixels
	var anchor = story_block.anchor
	var shown = mini(Rr3Assets.ED_WORDS_STORY_VISIBLE_HEIGHT, story_block.image.get_height() - anchor.y - pixels)
	story_block.region_enabled = true
	story_block.region_rect = Rect2(0, anchor.y + pixels, story_block.image.get_width(), maxi(0, shown))
	story_block.position = Vector2(Rr3Assets.ED_WORDS_STORY_TEXT_ORIGIN.x - anchor.x, Rr3Assets.ED_WORDS_STORY_TEXT_ORIGIN.y)

func _button(cel_index: int, box: Rect2i) -> Rr3CelSprite:
	var sprite = Rr3CelSprite.create(screen.stage.pack.sheet(Rr3Assets.ED_WORDS_BUTTONS), cel_index, box.position)
	_panel_holder.add_child(sprite)
	return sprite

func _show_highlight(button: Rr3CelSprite) -> void:
	_free_node(highlight)
	var region = button.sheet.cel_regions[button.cel].grow(-1)
	var source = button.sheet.atlas_texture.get_image().get_region(region)
	var pixels = source.get_data()
	for offset in range(0, pixels.size(), BYTES_PER_PIXEL):
		pixels[offset] = Rr3Assets.ED_WORDS_HIGHLIGHT_REMAP.get(int(pixels[offset]), pixels[offset])
	highlight = Sprite2D.new()
	highlight.centered = false
	highlight.use_parent_material = true
	highlight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	highlight.texture = ImageTexture.create_from_image(Image.create_from_data(region.size.x, region.size.y, false, source.get_format(), pixels))
	highlight.position = button.position + Vector2.ONE
	_panel_holder.add_child(highlight)

func _runs(text: String, ink: int, centered: bool) -> Array[TlcTextBlock.Run]:
	return Rr3TextRuns.build(text.replace("\r\n", "\n").replace("\r", "\n").strip_edges(), [], ink, centered)

func _centered_block(holder: Node2D, text: String, box: Rect2i, ink: int) -> TlcTextBlock:
	var block = _block(holder, _runs(text, ink, true), box.size.x, box.position)
	block.place(box.position + Vector2i(0, maxi(0, box.size.y - block.text_size().y) / 2))
	return block

func _block(holder: Node2D, runs: Array[TlcTextBlock.Run], width: int, point: Vector2i) -> TlcTextBlock:
	var block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, width, point)
	block.use_parent_material = true
	holder.add_child(block)
	return block

func _holder() -> Node2D:
	var holder = Node2D.new()
	holder.use_parent_material = true
	add_child(holder)
	return holder

func _panel_ink(box: Rect2i, ink: int) -> TlcInkRect:
	var rect = TlcInkRect.create(box, ink, true)
	_panel_holder.add_child(rect)
	return rect

func _free_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.free()
