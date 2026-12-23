class_name RrfProgressMarks
extends RefCounted

const TRACK = 0

var drawn: Array[Mark] = []
var _pack: TlcPack = null
var _images: Dictionary = {}

class Mark:
	extends RefCounted

	var activity = ""
	var sheet: TlcAnimationSheet = null
	var frame = 0
	var cel = 0
	var position = Vector2i.ZERO

	func rect() -> Rect2i:
		return Rect2i(position, sheet.cel_size(cel))

static func create(pack: TlcPack) -> RrfProgressMarks:
	var marks = RrfProgressMarks.new()
	marks._pack = pack
	return marks

func add(activity: String, sheet_key: String, frames: Array) -> void:
	var sheet = _pack.sheet(sheet_key)
	if sheet == null:
		push_error("RrfProgressMarks: sheet " + sheet_key + " is not in the pack")
		return
	for frame in frames:
		var event = sheet.frame_front_cel(TRACK, int(frame))
		if event == null:
			continue
		var mark = Mark.new()
		mark.activity = activity
		mark.sheet = sheet
		mark.frame = int(frame)
		mark.cel = event.code
		mark.position = Vector2i(event.offset_x, event.offset_y)
		drawn.append(mark)

func stamp(stage: TlcStage) -> void:
	for mark in drawn:
		stage.stamp_cel(mark.sheet, mark.cel, mark.position)

func build_node() -> Node2D:
	var node = Node2D.new()
	node.use_parent_material = true
	for mark in drawn:
		var sprite = Sprite2D.new()
		sprite.centered = false
		sprite.region_enabled = true
		sprite.use_parent_material = true
		sprite.texture = mark.sheet.atlas_texture
		sprite.region_rect = Rect2(mark.sheet.cel_regions[mark.cel])
		sprite.position = Vector2(mark.position)
		node.add_child(sprite)
	return node

func activity_at(point: Vector2i) -> String:
	for ii in range(drawn.size() - 1, -1, -1):
		var mark = drawn[ii]
		if mark.rect().has_point(point) and _is_opaque(mark, point - mark.position):
			return mark.activity
	return ""

func _is_opaque(mark: Mark, local: Vector2i) -> bool:
	if not _images.has(mark.sheet.key):
		_images[mark.sheet.key] = mark.sheet.atlas_texture.get_image()
	var region = mark.sheet.cel_regions[mark.cel]
	return _images[mark.sheet.key].get_pixelv(region.position + local).a > 0.0
