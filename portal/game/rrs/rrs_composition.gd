class_name RrsComposition
extends RefCounted

const SEQUENCE_KINDS = ["sequence", "sequence_region"]
const PLACED_KIND = "sequence"

var key = ""
var backdrop_key = ""
var palette_key = ""
var rows: Array = []
var _actors: Dictionary = {}

static func from_document(composition_key: String, document: Dictionary) -> RrsComposition:
	var composition = RrsComposition.new()
	composition.key = composition_key
	composition.backdrop_key = str(document.get("backdrop_key", ""))
	composition.palette_key = str(document.get("palette_key", ""))
	composition.rows = document.get("rows", [])
	return composition

func build(screen: RrsScreen, layer: int = 0, sets_palette: bool = true) -> void:
	if sets_palette and palette_key != "":
		screen.stage.set_palette(palette_key)
	if backdrop_key != "":
		screen.stage.set_background(backdrop_key)
	for row_index in rows.size():
		var row: Dictionary = rows[row_index]
		if row.kind != PLACED_KIND:
			continue
		var actor = screen.create_actor(str(row.key), layer)
		if actor == null:
			continue
		if row.position != null:
			actor.place_corner(Vector2i(int(row.position[0]), int(row.position[1])))
		if not row.sounds.is_empty():
			actor.cel_drawing.connect(_play_row_sounds.bind(screen, row.sounds))
		_actors[row_index] = actor

func release(screen: RrsScreen) -> void:
	for actor in _actors.values():
		screen.release_actor(actor)
	_actors.clear()

func find_row(lookup_number: int) -> int:
	for row_index in rows.size():
		if int(rows[row_index].lookup_number) == lookup_number:
			return row_index
	return -1

func row_actor(row_index: int) -> TlcActor:
	return _actors.get(row_index)

func actor(lookup_number: int) -> TlcActor:
	return row_actor(find_row(lookup_number))

func row_rect(row_index: int) -> Rect2i:
	if row_index < 0 or row_index >= rows.size():
		return Rect2i()
	var edges: Array = rows[row_index].rectangle
	var corner = Vector2i(int(edges[0]), int(edges[1]))
	return Rect2i(corner, Vector2i(int(edges[2]), int(edges[3])) - corner)

func region(lookup_number: int) -> Rect2i:
	return row_rect(find_row(lookup_number))

func _play_row_sounds(event_index: int, screen: RrsScreen, sounds: Array) -> void:
	for entry in sounds:
		if int(entry.event) == event_index:
			screen.play_sound(str(entry.key))
