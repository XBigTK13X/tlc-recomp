class_name RrfAnimalMapBoard
extends RefCounted

const NO_ANIMAL = -1
const TRACK = 0

var painting: TlcActor = null
var animals: Array[TlcActor] = []
var boxes: Array[Rect2i] = []
var ranks: Array[int] = []
var _sheet: TlcAnimationSheet = null
var _image: Image = null

static func create(screen: RrfScreen, habitat: int, set_number: int) -> RrfAnimalMapBoard:
	var board = RrfAnimalMapBoard.new()
	board._build(screen, habitat, set_number)
	return board

func is_drawn(animal: int, point: Vector2i) -> bool:
	if not boxes[animal].has_point(point):
		return false
	var region = _sheet.cel_regions[_sheet.frame_front_cel(TRACK, animal).code]
	return _image.get_pixelv(region.position + point - boxes[animal].position).a > 0.0

func animal_at(point: Vector2i) -> int:
	for animal in boxes.size():
		if is_drawn(animal, point):
			return animal
	return NO_ANIMAL

func _build(screen: RrfScreen, habitat: int, set_number: int) -> void:
	painting = screen.create_actor(RrfAssets.ANIMAL_MAP_PAINTING_SHEETS[habitat], RrfAssets.ANIMAL_MAP_PAINTING_LAYER)
	painting.show_frame(TRACK, 0)
	_sheet = screen.stage.pack.sheet(RrfAssets.ANIMAL_MAP_SET_SHEETS[set_number])
	_image = _sheet.atlas_texture.get_image()
	while _sheet.frame_start(TRACK, boxes.size()) >= 0:
		var cel = _sheet.frame_front_cel(TRACK, boxes.size())
		boxes.append(Rect2i(Vector2i(cel.offset_x, cel.offset_y), _sheet.cel_size(cel.code)))
	ranks = RrfAnimalMapRules.ranks(boxes)
	for animal in boxes.size():
		var actor = screen.create_actor(_sheet.key, RrfAssets.ANIMAL_MAP_ANIMAL_LAYER + 2 * ranks[animal])
		actor.show_frame(TRACK, animal)
		animals.append(actor)
