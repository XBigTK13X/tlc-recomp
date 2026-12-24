class_name RrfMissingNotesBoard
extends RefCounted

const TRACK = 0
const PLACE_COUNT = 14
const ARROW_BLINK_TICKS = 5
const NO_KEY = -1
const NO_PLACE = RrfMissingNotesRules.NO_PLACE

var places: Array[Vector2i] = []
var note_actors: Array[TlcActor] = []
var lit_actor: TlcActor = null
var key_actor: TlcActor = null
var pressed_actor: TlcActor = null
var tile_actor: TlcActor = null
var arrow_actor: TlcActor = null
var shown_notes: Array[int] = []
var lit_place = NO_PLACE
var lit_key = NO_KEY
var pressed_key = NO_KEY
var arrow_place = NO_PLACE
var arrow_frame = 0
var _arrow_ticks = 0
var _half = 0
var _key_sheet: TlcAnimationSheet = null
var _key_image: Image = null

static func create(screen: RrfScreen) -> RrfMissingNotesBoard:
	var board = RrfMissingNotesBoard.new()
	board._build(screen)
	return board

func lay(shown: Array[int]) -> void:
	release()
	hide_arrow()
	shown_notes = shown
	_half = shown.size() >> 1
	for place in PLACE_COUNT:
		if place >= shown.size():
			_hide(note_actors[place])
			continue
		note_actors[place].move_to(place_position(place))
		_show_note(note_actors[place], place)

func place_position(place: int) -> Vector2i:
	return places[RrfMissingNotesRules.place_frame(place, _half)]

func light(place: int) -> void:
	lit_place = place
	_hide(note_actors[place])
	lit_actor.move_to(place_position(place))
	_show_note(lit_actor, place)

func light_key(key: int) -> void:
	lit_key = key
	key_actor.show_frame(TRACK, key)

func press_key(key: int) -> void:
	pressed_key = key
	pressed_actor.show_frame(TRACK, key)
	tile_actor.show_frame(TRACK, key)

func release() -> void:
	if lit_place != NO_PLACE:
		_hide(lit_actor)
		_show_note(note_actors[lit_place], lit_place)
	lit_place = NO_PLACE
	lit_key = NO_KEY
	pressed_key = NO_KEY
	_hide(key_actor)
	_hide(pressed_actor)
	_hide(tile_actor)

func show_arrow(place: int) -> void:
	arrow_place = place
	_arrow_ticks = 0
	arrow_frame = 0
	arrow_actor.move_to(place_position(place) + RrfAssets.MISSING_NOTES_ARROW_OFFSET)
	arrow_actor.show_frame(TRACK, arrow_frame)

func hide_arrow() -> void:
	arrow_place = NO_PLACE
	_hide(arrow_actor)

func step_arrow(is_waiting: bool) -> void:
	if arrow_place == NO_PLACE:
		return
	_arrow_ticks = _arrow_ticks + 1 if is_waiting else 0
	var frame = (_arrow_ticks / ARROW_BLINK_TICKS) % 2
	if frame != arrow_frame:
		arrow_frame = frame
		arrow_actor.show_frame(TRACK, arrow_frame)

func key_at(point: Vector2i) -> int:
	for key in RrfMissingNotesRules.KEY_COUNT:
		if is_key_drawn(key, point):
			return key
	return NO_KEY

func is_key_drawn(key: int, point: Vector2i) -> bool:
	var cel = _key_sheet.frame_front_cel(TRACK, key)
	var box = Rect2i(Vector2i(cel.offset_x, cel.offset_y), _key_sheet.cel_size(cel.code))
	if not box.has_point(point):
		return false
	var region = _key_sheet.cel_regions[cel.code]
	return _key_image.get_pixelv(region.position + point - box.position).a > 0.0

func _hide(actor: TlcActor) -> void:
	actor.show_frame(TRACK, RrfCharacterSheet.HIDDEN_FRAME)

func _show_note(actor: TlcActor, place: int) -> void:
	actor.show_frame(TRACK, RrfMissingNotesRules.note_frame(shown_notes[place]))

func _build(screen: RrfScreen) -> void:
	var place_sheet = screen.stage.pack.sheet(RrfAssets.MISSING_NOTES_PLACE_SHEET)
	while place_sheet.frame_start(TRACK, places.size()) >= 0:
		var cel = place_sheet.frame_front_cel(TRACK, places.size())
		places.append(Vector2i(cel.offset_x, cel.offset_y))
	_key_sheet = screen.stage.pack.sheet(RrfAssets.MISSING_NOTES_KEY_SHEET)
	_key_image = _key_sheet.atlas_texture.get_image()
	for place in PLACE_COUNT:
		note_actors.append(_actor(screen, RrfAssets.MISSING_NOTES_NOTE_SHEET, RrfAssets.MISSING_NOTES_NOTE_LAYER))
	lit_actor = _actor(screen, RrfAssets.MISSING_NOTES_LIT_SHEET, RrfAssets.MISSING_NOTES_NOTE_LAYER)
	tile_actor = _actor(screen, RrfAssets.MISSING_NOTES_TILE_SHEET, RrfAssets.MISSING_NOTES_KEY_LAYER)
	key_actor = _actor(screen, RrfAssets.MISSING_NOTES_KEY_SHEET, RrfAssets.MISSING_NOTES_KEY_LAYER)
	pressed_actor = _actor(screen, RrfAssets.MISSING_NOTES_PRESSED_SHEET, RrfAssets.MISSING_NOTES_KEY_LAYER)
	arrow_actor = _actor(screen, RrfAssets.MISSING_NOTES_ARROW_SHEET, RrfAssets.MISSING_NOTES_ARROW_LAYER)

func _actor(screen: RrfScreen, sheet_key: String, layer: int) -> TlcActor:
	var actor = screen.create_actor(sheet_key, layer)
	_hide(actor)
	return actor
