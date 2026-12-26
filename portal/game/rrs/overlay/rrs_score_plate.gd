class_name RrsScorePlate
extends RefCounted

enum Kind { ACTIVITY, TOTAL }

const MAXIMUM_ACTIVITY_POINTS = 30000
const PICTURE_EVENT = 1

var kind = Kind.TOTAL
var value = 0
var actor: TlcActor = null
var ink_text: RrsInkText = null
var _corner = Vector2i.ZERO
var _base = Vector2i.ZERO

static func create(screen: RrsScreen, plate_kind: Kind, points: int, layer: int) -> RrsScorePlate:
	var plate = RrsScorePlate.new()
	plate.kind = plate_kind
	plate.value = points
	var row = RrsAssets.BEZEL_TOTAL_POINTS_ROW if plate_kind == Kind.TOTAL else RrsAssets.BEZEL_ACTIVITY_POINTS_ROW
	var view = screen.composition(RrsAssets.BEZEL_COMPOSITION)
	var rect = view.row_rect(row)
	plate._corner = rect.position
	plate.actor = screen.create_actor(str(view.rows[row].key), layer)
	plate.actor.place_corner(plate._corner)
	plate._base = plate.actor.base_position
	plate.actor.show_event(PICTURE_EVENT)
	var point = Vector2i(rect.end.x - RrsAssets.BEZEL_POINTS_RIGHT_MARGIN, RrsAssets.BEZEL_POINTS_BASELINE)
	plate.ink_text = RrsInkText.create(screen, RrsAssets.SHELL_FONT, RrsBezelRules.points_text(points), RrsAssets.BEZEL_POINTS_INK, point, RrsInkText.Alignment.RIGHT, layer + 1)
	return plate

func set_value(points: int) -> void:
	value = points
	ink_text.set_text(RrsBezelRules.points_text(points))

func add(points: int) -> void:
	var maximum = RrsProgress.MAXIMUM_TOTAL_POINTS if kind == Kind.TOTAL else MAXIMUM_ACTIVITY_POINTS
	set_value(mini(value + points, maximum))

func set_visible(shown: bool) -> void:
	actor.visible = shown
	ink_text.actor.visible = shown

func is_visible() -> bool:
	return actor.visible

func set_offset(offset: Vector2i) -> void:
	actor.move_to(_base + offset)
	ink_text.set_offset(offset)

func is_opaque_at(point: Vector2i) -> bool:
	return actor.is_opaque_at(point)
