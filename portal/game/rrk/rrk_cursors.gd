class_name RrkCursors
extends RefCounted

const KIND = "cursors"
const HOT_SPOT_SEQUENCE = "HotSpot"

static func add_to(cursors: TlcCursors, cursor_name: String, description: Dictionary, atlas_image: Image) -> void:
	var cel = description.cels[0]
	var region = Rect2i(int(cel.atlas_x), int(cel.atlas_y), int(cel.width), int(cel.height))
	var hot_point = Vector2i.ZERO
	var sequence = description.sequences.get(HOT_SPOT_SEQUENCE, {})
	if sequence.has("placements") and not sequence.placements.is_empty():
		var placement = sequence.placements[0]
		hot_point = Vector2i(int(placement.x), int(placement.y))
	cursors.add_cursor(cursor_name, atlas_image, region, hot_point)
