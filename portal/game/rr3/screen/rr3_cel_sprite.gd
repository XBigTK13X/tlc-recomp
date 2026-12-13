class_name Rr3CelSprite
extends Sprite2D

var sheet: TlcAnimationSheet = null
var cel = 0

static func create(cel_sheet: TlcAnimationSheet, cel_index: int, point: Vector2i) -> Rr3CelSprite:
	var sprite = Rr3CelSprite.new()
	sprite.sheet = cel_sheet
	sprite.texture = cel_sheet.atlas_texture
	sprite.position = Vector2(point)
	sprite.show_cel(cel_index)
	return sprite

func _init() -> void:
	centered = false
	region_enabled = true
	use_parent_material = true

func show_cel(cel_index: int) -> void:
	cel = cel_index
	region_rect = Rect2(sheet.cel_regions[cel_index])
