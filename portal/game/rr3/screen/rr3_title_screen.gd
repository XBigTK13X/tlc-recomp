class_name Rr3TitleScreen
extends Rr3OpeningScreen

const BYTES_PER_PIXEL = 2
const OPAQUE = 255

var highlights: Array[Sprite2D] = []

func enter() -> void:
	segment = Rr3Assets.OpeningSegment.TITLES
	super()
	show_scene(Rr3Assets.OPENING_TITLE_PALETTE, Rr3Assets.OPENING_TITLE_BACKGROUND)
	actor = add_actor(_title_actor(), Rr3Assets.OPENING_ACTOR_LAYER)
	start_script(_run_titles)

func _title_actor() -> TlcActor:
	var script = stage.pack.sheet(Rr3Assets.OPENING_TITLE_SCRIPT)
	var images: Array[Image] = []
	var regions: Array[Rect2i] = []
	var atlas_size = Vector2i.ZERO
	for sheet_key in Rr3Assets.OPENING_TITLE_CEL_SHEETS:
		var cel_sheet = stage.pack.sheet(sheet_key)
		var image = cel_sheet.atlas_texture.get_image()
		for region in cel_sheet.cel_regions:
			regions.append(Rect2i(region.position + Vector2i(0, atlas_size.y), region.size))
		images.append(image)
		atlas_size = Vector2i(maxi(atlas_size.x, image.get_width()), atlas_size.y + image.get_height())
	var atlas = Image.create_empty(atlas_size.x, atlas_size.y, false, Image.FORMAT_LA8)
	var top = 0
	for image in images:
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(0, top))
		top += image.get_height()
	var tracks: Array = script.tracks.map(_holding_track)
	var sheet = TlcAnimationSheet.create(script.key, tracks, regions, ImageTexture.create_from_image(atlas))
	sheet.persistent_cel_flags = script.persistent_cel_flags
	sheet.uses_absolute_coordinates = script.uses_absolute_coordinates
	var created = TlcActor.new()
	created.load_sheet(sheet)
	return created

func _holding_track(source_track: Array) -> Array[TlcAnimationEvent]:
	var track: Array[TlcAnimationEvent] = []
	track.assign(source_track)
	for ii in range(track.size() - 1, -1, -1):
		if track[ii].code == TlcActor.AnimationCode.SET_COMPOSITE_COUNT:
			track.insert(ii, TlcAnimationEvent.create(0, 0, TlcActor.AnimationCode.HOLD, 0))
			break
	return track

func _run_titles() -> void:
	for track_index in Rr3Assets.OpeningTitleTrack.values():
		if not await _play_track(track_index):
			return
		if Rr3Assets.OPENING_TITLE_HIGHLIGHT_RECTS.has(track_index):
			_highlight(Rr3Assets.OPENING_TITLE_HIGHLIGHT_RECTS[track_index])
		if not await _pause_with_narration(track_index):
			return
	if not await _wait_for_top():
		return
	advance(true)

func _play_track(track_index: int) -> bool:
	actor.play(track_index)
	var cue = ""
	if track_index < Rr3Assets.OPENING_TITLE_CUE_SOUNDS.size():
		cue = Rr3Assets.OPENING_TITLE_CUE_SOUNDS[track_index]
	if cue != "":
		if not await sequence.wait_ticks(Rr3Assets.OPENING_TITLE_CUE_TICKS[track_index]):
			return false
		start_line(cue)
	if not await sequence.until_held(actor):
		return false
	return await sequence.until_sound_idle()

func _pause_with_narration(track_index: int) -> bool:
	var pause_ticks = ceili(float(Rr3Assets.OPENING_TITLE_PAUSE_MILLISECONDS) / TlcSequence.MILLISECONDS_PER_TICK)
	var end_tick = sequence.clock.tick_count + pause_ticks
	if track_index < Rr3Assets.OPENING_TITLE_NARRATION_SOUNDS.size():
		if not await say_line(Rr3Assets.OPENING_TITLE_NARRATION_SOUNDS[track_index]):
			return false
	return await sequence.until(func(): return sequence.clock.tick_count >= end_tick)

func _highlight(rect: Rect2i) -> void:
	var composite = stage.pack.background_image(Rr3Assets.OPENING_TITLE_BACKGROUND).get_region(rect)
	var pixels = composite.get_data()
	var atlas = actor.sheet.atlas_texture.get_image()
	var atlas_pixels = atlas.get_data()
	for drawn in actor.drawn_cels:
		var region = actor.sheet.cel_regions[drawn.cel]
		var overlap = rect.intersection(Rect2i(drawn.position, region.size))
		for image_y in range(overlap.position.y, overlap.end.y):
			for image_x in range(overlap.position.x, overlap.end.x):
				var source = region.position + Vector2i(image_x, image_y) - drawn.position
				var offset = (source.y * atlas.get_width() + source.x) * BYTES_PER_PIXEL
				if atlas_pixels[offset + 1] != 0:
					pixels[(image_y - rect.position.y) * rect.size.x + image_x - rect.position.x] = atlas_pixels[offset]
	var swapped = PackedByteArray()
	swapped.resize(pixels.size() * BYTES_PER_PIXEL)
	var indices = Rr3Assets.OPENING_TITLE_HIGHLIGHT_INDICES
	for ii in pixels.size():
		var position_in_swap = indices.find(pixels[ii])
		swapped[ii * BYTES_PER_PIXEL] = pixels[ii] if position_in_swap < 0 else indices[1 - position_in_swap]
		swapped[ii * BYTES_PER_PIXEL + 1] = OPAQUE
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.use_parent_material = true
	sprite.position = Vector2(rect.position)
	sprite.texture = ImageTexture.create_from_image(Image.create_from_data(rect.size.x, rect.size.y, false, Image.FORMAT_LA8, swapped))
	add_widget(sprite)
	highlights.append(sprite)
