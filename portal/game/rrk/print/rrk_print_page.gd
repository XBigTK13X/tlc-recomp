class_name RrkPrintPage
extends TlcPrintPage

static func page_size(rect: Rect2i) -> Vector2i:
	return Vector2i(rect.size.x, rect.size.y + 2 * RrkAssets.PRINT_MARGIN)

static func compose(pack: TlcPack, face: RrkTextFace, palette_key: String, background_key: String, rect: Rect2i, sprites: Array, title: String, subtitle: String) -> Image:
	var page = TlcPrintPage.create(page_size(rect), pack.palette_bytes(palette_key))
	page.clip = Rect2i(Vector2i(0, RrkAssets.PRINT_MARGIN), rect.size)
	var backdrop = pack.background_image(background_key)
	if backdrop != null:
		page.stamp_indexed(backdrop, rect, page.clip.position)
	for sprite in sprites:
		_stamp_sprite(page, sprite, page.clip.position - rect.position)
	page.stamp_line(face, title, RrkAssets.PRINT_MARGIN / 2)
	page.stamp_line(face, subtitle, RrkAssets.PRINT_MARGIN + rect.size.y + RrkAssets.PRINT_MARGIN / 2)
	return page.image()

static func _stamp_sprite(page: TlcPrintPage, sprite: Node2D, offset: Vector2i) -> void:
	if not sprite.visible:
		return
	if sprite is RrkAnimationPlayer:
		if sprite.current_cel < 0:
			return
		var point = Vector2i(sprite.position) + sprite.cel_origin
		page.stamp_indexed(sprite.atlas_image, sprite.cel_regions[sprite.current_cel], point + offset)
	elif sprite is Sprite2D and sprite.texture != null:
		var image: Image = sprite.current_image() if sprite is TlcIndexedCanvas else sprite.texture.get_image()
		page.stamp_indexed(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(sprite.position) + offset)
