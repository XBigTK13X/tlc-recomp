class_name TlcCelSprites
extends RefCounted

const NO_LEFT_EDGE = -0x80000000

var left_edge = NO_LEFT_EDGE:
	set(value):
		left_edge = value
		for ii in _drawn.size():
			_place(ii)
var mirrored = false:
	set(value):
		mirrored = value
		for ii in _drawn.size():
			_place(ii)
var _regions: Array[Rect2i] = []
var _owner: Node2D
var _drawn: Array[Dictionary]
var _sprites: Array[Sprite2D] = []

func _init(owner_node: Node2D, drawn_cels: Array[Dictionary]) -> void:
	_owner = owner_node
	_drawn = drawn_cels

func show(sheet: TlcAnimationSheet, cel_index: int, cel_position: Vector2i) -> void:
	var sprite: Sprite2D
	if _drawn.size() < _sprites.size():
		sprite = _sprites[_drawn.size()]
	else:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.region_enabled = true
		sprite.use_parent_material = true
		_sprites.append(sprite)
		_owner.add_child(sprite)
		_owner.move_child(sprite, _sprites.size() - 1)
	sprite.texture = sheet.atlas_texture
	_regions.resize(_drawn.size())
	_regions.append(sheet.cel_regions[cel_index])
	_drawn.append({"cel": cel_index, "position": cel_position})
	_place(_drawn.size() - 1)

func shift(offset: Vector2i) -> void:
	for ii in _drawn.size():
		_drawn[ii].position += offset
		_place(ii)

func clear() -> void:
	_drawn.clear()
	for sprite in _sprites:
		sprite.visible = false

func is_opaque_at(atlas_image: Image, point: Vector2i) -> bool:
	for ii in _drawn.size():
		var region = _regions[ii]
		var cel_point: Vector2i = point - _drawn[ii].position
		if not Rect2i(Vector2i.ZERO, region.size).has_point(cel_point) or (left_edge != NO_LEFT_EDGE and point.x < left_edge):
			continue
		if mirrored:
			cel_point.x = region.size.x - 1 - cel_point.x
		if atlas_image.get_pixelv(region.position + cel_point).a > 0.0:
			return true
	return false

func _place(index: int) -> void:
	var region = _regions[index]
	var cel_position: Vector2i = _drawn[index].position
	var cut = 0 if left_edge == NO_LEFT_EDGE else maxi(left_edge - cel_position.x, 0)
	var sprite = _sprites[index]
	sprite.visible = cut < region.size.x
	sprite.flip_h = mirrored
	sprite.region_rect = Rect2(region.grow_individual(0, 0, -cut, 0) if mirrored else region.grow_individual(-cut, 0, 0, 0))
	sprite.position = Vector2(cel_position + Vector2i(cut, 0))
