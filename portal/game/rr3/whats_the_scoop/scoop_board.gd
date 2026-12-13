class_name Rr3ScoopBoard
extends RefCounted

const BACKGROUND_SIZE = Vector2i(512, 384)
const BYTES_PER_PIXEL = 2
const OPAQUE = 255
const IDLE_LAYER = 1
const PLATE_LAYER = 2
const BOX_LAYER = 3
const BEHIND_EDGE_LAYER = 4
const EDGE_LAYER = 5
const FRONT_LAYER = 10
const FOREGROUND_LAYER = 20
const EFFECT_PRIORITY = 4

var screen: Rr3ScoopScreen = null
var level = 0
var highlighted_desk = 0
var image: Image = null
var idles: Array[TlcActor] = []
var poses: Array[TlcActor] = []
var foreground: Array[TlcActor] = []
var desk_edge: TlcActor = null
var plate: TlcActor = null
var phrase_block: TlcTextBlock = null
var overlay: Node2D = null
var _base_image: Image = null
var _texture: ImageTexture = null
var _desk_parts: Array[int] = []
var _phrase_text = ""
var _effect_key = ""

static func create(board_screen: Rr3ScoopScreen) -> Rr3ScoopBoard:
	var board = Rr3ScoopBoard.new()
	board.screen = board_screen
	board.overlay = Node2D.new()
	board.overlay.use_parent_material = true
	board.screen.add_widget(board.overlay)
	board._add_pieces()
	return board

func load_level(board_level: int) -> void:
	level = board_level
	_desk_parts.clear()
	highlighted_desk = 0
	clear_phrase()
	clear_poses()
	screen.stage.set_palette(Rr3Assets.SCOOP_BOARD_PALETTES[level])
	_base_image = _compose()
	image = _base_image
	_texture = ImageTexture.create_from_image(image)
	screen.stage.set_background_texture(_texture)
	restart_idles()

func show_desks(desk_parts: Array[int], selected_desk: int) -> void:
	_desk_parts = desk_parts
	_base_image = _compose()
	highlight(selected_desk)

func highlight(desk: int) -> void:
	highlighted_desk = desk
	image = _base_image.duplicate()
	if not _desk_parts.is_empty():
		var box: Rect2i = Rr3Assets.SCOOP_LABEL_RECTS[desk]
		image.blit_rect(_remapped(image.get_region(box)), Rect2i(Vector2i.ZERO, box.size), box.position)
	_texture.update(image)

func restart_idles() -> void:
	for idle in idles:
		if idle.state == TlcActor.ActorState.STOPPED:
			idle.play(Rr3Assets.SheetTrack.FIRST)

func stop_idle_when_drawn(desk: int, replacement: TlcActor) -> void:
	replacement.cel_drawing.connect(func(_event_index):
		idles[desk].stop()
		idles[desk].apply_pending_erase(), CONNECT_ONE_SHOT)

func play_sheet(sheet_key: String, layer: int, sound_base: int) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(screen.stage.pack.sheet(sheet_key)))
	screen.add_actor(actor, layer)
	actor.screen_callback.connect(_on_sheet_sound.bind(sound_base))
	actor.play(Rr3Assets.SheetTrack.FIRST)
	return actor

func rest(actor: TlcActor) -> void:
	var still = Rr3SheetPoses.final_frame(actor.sheet)
	if still != null:
		var pose = TlcActor.new()
		pose.load_sheet(still)
		screen.add_actor(pose, actor.layer - screen.layer_base)
		pose.show_still(Rr3Assets.SheetTrack.FIRST)
		poses.append(pose)
	screen.release_actor(actor)

func clear_poses() -> void:
	for pose in poses:
		screen.release_actor(pose)
	poses.clear()

func show_phrase(text: String) -> void:
	_phrase_text = text
	plate = _still(Rr3Assets.SCOOP_PHRASE_PLATE, Rr3Assets.SCOOP_PHRASE_PLATE, PLATE_LAYER, Rr3Assets.SCOOP_PHRASE_RECT.position)
	_write_phrase(Rr3Assets.SCOOP_TEXT_INK)

func highlight_phrase(highlighted: bool) -> void:
	if plate == null:
		return
	var source = screen.stage.pack.sheet(Rr3Assets.SCOOP_PHRASE_PLATE)
	if highlighted:
		var recolored = _remapped(_cel_image(Rr3Assets.SCOOP_PHRASE_PLATE, 0))
		var region: Array[Rect2i] = [Rect2i(Vector2i.ZERO, recolored.get_size())]
		source = TlcAnimationSheet.create(source.key, source.tracks, region, ImageTexture.create_from_image(recolored))
	plate.load_sheet(source)
	plate.show_still(Rr3Assets.SheetTrack.FIRST)
	_write_phrase(Rr3Assets.SCOOP_HIGHLIGHT_INK if highlighted else Rr3Assets.SCOOP_TEXT_INK)

func clear_phrase() -> void:
	screen.release_actor(plate)
	plate = null
	_free_phrase_block()
	_phrase_text = ""

func show_still(sheet_key: String, layer: int, point: Vector2i) -> TlcActor:
	return _still(sheet_key, sheet_key, layer, point)

func _still(sheet_key: String, actor_name: String, layer: int, point: Vector2i) -> TlcActor:
	var actor = screen.create_still_actor(sheet_key, layer, point)
	actor.name = actor_name.replace(":", "_")
	return actor

func _add_pieces() -> void:
	for ii in Rr3Assets.SCOOP_DESK_IDLES.size():
		var idle = screen.create_actor(Rr3Assets.SCOOP_DESK_IDLES[ii], IDLE_LAYER)
		idle.screen_callback.connect(_on_sheet_sound.bind(Rr3Assets.SCOOP_IDLE_SOUND_BASE))
		idles.append(idle)
	var source = screen.stage.pack.sheet(Rr3Assets.SCOOP_FOREGROUND_PIECES)
	for ii in Rr3Assets.SCOOP_FOREGROUND_POSITIONS.size():
		var point: Vector2i = Rr3Assets.SCOOP_FOREGROUND_POSITIONS[ii]
		var track: Array[TlcAnimationEvent] = [
			TlcAnimationEvent.create(point.x, point.y, ii, 0),
			TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0),
		]
		var actor = TlcActor.new()
		actor.load_sheet(TlcAnimationSheet.create(source.key, [track], source.cel_regions, source.atlas_texture))
		screen.add_actor(actor, FOREGROUND_LAYER)
		actor.show_still(Rr3Assets.SheetTrack.FIRST)
		foreground.append(actor)
	desk_edge = show_still(Rr3Assets.SCOOP_DESK_EDGE, EDGE_LAYER, Rr3Assets.SCOOP_DESK_EDGE_POSITION)

func _write_phrase(ink: int) -> void:
	_free_phrase_block()
	var box = Rr3Assets.SCOOP_PHRASE_RECT
	var runs = Rr3TextRuns.build(_phrase_text, [], ink, true)
	phrase_block = TlcTextBlock.create(screen.stage.pack.font(Rr3Assets.FONT), runs, box.size.x, box.position)
	if phrase_block.text_size().y < Rr3Assets.SCOOP_PHRASE_SINGLE_LINE_LIMIT:
		phrase_block.place(box.position + Vector2i(0, Rr3Assets.SCOOP_PHRASE_SINGLE_LINE_OFFSET))
	overlay.add_child(phrase_block)

func _free_phrase_block() -> void:
	if phrase_block != null:
		overlay.remove_child(phrase_block)
		phrase_block.free()
		phrase_block = null

func _cel_image(sheet_key: String, cel_index: int) -> Image:
	var sheet = screen.stage.pack.sheet(sheet_key)
	return sheet.atlas_texture.get_image().get_region(sheet.cel_regions[cel_index])

func _compose() -> Image:
	var pixels = PackedByteArray()
	pixels.resize(BACKGROUND_SIZE.x * BACKGROUND_SIZE.y * BYTES_PER_PIXEL)
	for ii in BACKGROUND_SIZE.x * BACKGROUND_SIZE.y:
		pixels[ii * BYTES_PER_PIXEL] = Rr3Assets.ACTIVITY_FRAME_FILL_INK
		pixels[ii * BYTES_PER_PIXEL + 1] = OPAQUE
	var composed = Image.create_from_data(BACKGROUND_SIZE.x, BACKGROUND_SIZE.y, false, Image.FORMAT_LA8, pixels)
	_blit(composed, Rr3Assets.SCOOP_BOARD_PICTURES[level], 0, Rr3Assets.SCOOP_BOARD_PICTURE_POSITION)
	for desk in _desk_parts.size():
		var point: Vector2i = Rr3Assets.SCOOP_LABEL_RECTS[desk].position
		_blit(composed, Rr3Assets.SCOOP_LABELS, Rr3Assets.SCOOP_LABEL_PLATE_CEL, point)
		_blit(composed, Rr3Assets.SCOOP_LABELS, _desk_parts[desk], point + Vector2i(0, Rr3Assets.SCOOP_LABEL_PART_OFFSET_Y))
	return composed

func _blit(target: Image, sheet_key: String, cel_index: int, point: Vector2i) -> void:
	var cel = _cel_image(sheet_key, cel_index)
	target.blit_rect_mask(cel, cel, Rect2i(Vector2i.ZERO, cel.get_size()), point)

func _remapped(source: Image) -> Image:
	var pixels = source.get_data()
	for offset in range(0, pixels.size(), BYTES_PER_PIXEL):
		pixels[offset] = Rr3Assets.SCOOP_HIGHLIGHT_REMAP.get(int(pixels[offset]), pixels[offset])
	return Image.create_from_data(source.get_width(), source.get_height(), false, Image.FORMAT_LA8, pixels)

func _on_sheet_sound(code: int, event: TlcAnimationEvent, sound_base: int) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect_key):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START or screen.voices.speaking:
		return
	_effect_key = screen.module.bank_sound(Rr3Assets.SCOOP_BOARD_BANK, event.offset_x + sound_base)
	if _effect_key != "":
		channel.play(_effect_key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
