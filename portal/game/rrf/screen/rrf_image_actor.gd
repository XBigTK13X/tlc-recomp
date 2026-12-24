class_name RrfImageActor
extends RefCounted

static func sheet(image: Image) -> TlcAnimationSheet:
	var events: Array[TlcAnimationEvent] = [
		TlcAnimationEvent.create(0, 0, 0, 0),
		TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.END, 0),
	]
	var regions: Array[Rect2i] = [Rect2i(Vector2i.ZERO, image.get_size())]
	return TlcAnimationSheet.create("image", [events], regions, ImageTexture.create_from_image(image))

static func actor(screen: RrfScreen, image_sheet: TlcAnimationSheet, layer: int, position: Vector2i) -> TlcActor:
	var created = TlcActor.new()
	created.load_sheet(image_sheet)
	created.base_position = position
	screen.add_actor(created, layer)
	created.show_frame(0, 0)
	return created
