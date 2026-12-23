class_name TlcCelSprites
extends RefCounted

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
	sprite.region_rect = Rect2(sheet.cel_regions[cel_index])
	sprite.position = Vector2(cel_position)
	sprite.visible = true
	_drawn.append({"cel": cel_index, "position": cel_position})

func shift(offset: Vector2i) -> void:
	for ii in _drawn.size():
		_drawn[ii].position += offset
		_sprites[ii].position = Vector2(_drawn[ii].position)

func clear() -> void:
	_drawn.clear()
	for sprite in _sprites:
		sprite.visible = false
