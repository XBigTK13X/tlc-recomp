extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const PROBE_BACKGROUND = Rr1Assets.ENTRANCE_BACKGROUND
const WRONG_PALETTE = Rr1Assets.BOOT_PALETTE
const PROBE_SHEET_CONTAINER = "RR1_256"
const RENDER_FRAMES = 3

var _viewport: SubViewport

func run(runner: Node) -> void:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return
	var catalog_root = EngineTestSupport.catalog_directory()
	var catalog_directory = catalog_root.path_join(pack.game_id()).path_join("backgrounds")
	if catalog_root == "" or not DirAccess.dir_exists_absolute(catalog_directory):
		print("SKIP: render suite, no catalog at " + catalog_directory)
		pack.close()
		return
	_viewport = SubViewport.new()
	_viewport.size = TlcStage.NATIVE_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	runner.add_child(_viewport)
	await _test_backgrounds(runner, pack, catalog_directory)
	await _test_cel_transparency(runner, pack, catalog_directory)
	_viewport.queue_free()
	pack.close()

func _test_backgrounds(runner: Node, pack: TlcPack, catalog_directory: String) -> void:
	var keys = pack.keys(TlcPack.KIND_BACKGROUNDS)
	var compared = 0
	for key in keys:
		var stage = TlcStage.create(pack)
		stage.set_palette(key)
		stage.set_background(key)
		var rendered = await _render(stage)
		var expected = _catalog_background(catalog_directory, key)
		var differing = _count_differing_pixels(rendered, expected, Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE))
		runner.assert_true(differing == 0, "background " + key + " renders through its palette with zero differing pixels (" + str(differing) + ")")
		compared += 1
	runner.assert_true(compared == 9, "all 9 backgrounds were compared")
	var wrong_stage = TlcStage.create(pack)
	wrong_stage.set_palette(WRONG_PALETTE)
	wrong_stage.set_background(PROBE_BACKGROUND)
	var wrong_render = await _render(wrong_stage)
	var wrong_differing = _count_differing_pixels(wrong_render, _catalog_background(catalog_directory, PROBE_BACKGROUND), Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE))
	runner.assert_true(wrong_differing > 0, "switching the palette changes the rendered colors (" + str(wrong_differing) + " pixels differ under " + WRONG_PALETTE + ")")

func _test_cel_transparency(runner: Node, pack: TlcPack, catalog_directory: String) -> void:
	var probe = _find_probe_cel(pack)
	runner.assert_true(not probe.is_empty(), "found a cel with opaque index-0 pixels and transparent pixels")
	if probe.is_empty():
		return
	var sheet: TlcAnimationSheet = probe.sheet
	var cel_index: int = probe.cel
	var cel_size = sheet.cel_size(cel_index)
	var cel_position = (TlcStage.NATIVE_SIZE - cel_size) / 2
	var event = TlcAnimationEvent.create(cel_position.x, cel_position.y, cel_index, 0)
	var track: Array[TlcAnimationEvent] = [event]
	var probe_sheet = TlcAnimationSheet.create("PROBE:" + sheet.key, [track], sheet.cel_regions, sheet.atlas_texture)
	var stage = TlcStage.create(pack)
	stage.set_palette(PROBE_BACKGROUND)
	stage.set_background(PROBE_BACKGROUND)
	var actor = TlcActor.new()
	actor.load_sheet(probe_sheet)
	stage.add_actor(actor, 0)
	actor.show_still(0)
	stage.step_actors()
	var rendered = await _render(stage)
	var background = _catalog_background(catalog_directory, PROBE_BACKGROUND)
	var palette = pack.palette_bytes(PROBE_BACKGROUND)
	var atlas: Image = sheet.atlas_texture.get_image()
	var region = sheet.cel_regions[cel_index]
	var expected = background.duplicate()
	var white_pixels = 0
	var white_correct = 0
	var see_through = 0
	var atlas_bytes = atlas.get_data()
	for yy in cel_size.y:
		for xx in cel_size.x:
			var offset = ((region.position.y + yy) * atlas.get_width() + region.position.x + xx) * 2
			var palette_index = atlas_bytes[offset]
			var opaque = atlas_bytes[offset + 1] == 255
			var screen_position = cel_position + Vector2i(xx, yy)
			if opaque:
				expected.set_pixelv(screen_position, Color8(palette[palette_index * 3], palette[palette_index * 3 + 1], palette[palette_index * 3 + 2]))
				if palette_index == 0:
					white_pixels += 1
					if rendered.get_pixelv(screen_position) == Color8(255, 255, 255):
						white_correct += 1
			else:
				see_through += 1
	var differing = _count_differing_pixels(rendered, expected, Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE))
	runner.assert_true(white_pixels > 0 and white_correct == white_pixels, "opaque index-0 cel pixels of " + sheet.key + " cel " + str(cel_index) + " render white (" + str(white_correct) + "/" + str(white_pixels) + ")")
	runner.assert_true(see_through > 0 and differing == 0, "RLE-transparent cel pixels show the background and the frame matches exactly (" + str(differing) + " differing)")

func _find_probe_cel(pack: TlcPack) -> Dictionary:
	for key in pack.keys(TlcPack.KIND_SHEETS):
		if not key.begins_with(PROBE_SHEET_CONTAINER + ":"):
			continue
		var sheet = pack.sheet(key)
		var atlas = sheet.atlas_texture.get_image()
		var atlas_bytes = atlas.get_data()
		for cel_index in sheet.cel_count:
			var region = sheet.cel_regions[cel_index]
			if region.size.x > TlcStage.NATIVE_SIZE.x or region.size.y > TlcStage.NATIVE_SIZE.y:
				continue
			var has_white = false
			var has_transparent = false
			for yy in region.size.y:
				for xx in region.size.x:
					var offset = ((region.position.y + yy) * atlas.get_width() + region.position.x + xx) * 2
					if atlas_bytes[offset + 1] == 0:
						has_transparent = true
					elif atlas_bytes[offset] == 0:
						has_white = true
			if has_white and has_transparent:
				return {"sheet": sheet, "cel": cel_index}
	return {}

func _render(stage: TlcStage) -> Image:
	for child in _viewport.get_children():
		_viewport.remove_child(child)
		child.free()
	_viewport.add_child(stage)
	for frame_index in RENDER_FRAMES:
		await RenderingServer.frame_post_draw
	var image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func _catalog_background(catalog_directory: String, key: String) -> Image:
	var image = Image.load_from_file(catalog_directory.path_join(key.get_slice(":", 1) + ".png"))
	if image != null:
		image.convert(Image.FORMAT_RGB8)
	return image

func _count_differing_pixels(rendered: Image, expected: Image, area: Rect2i) -> int:
	if rendered == null or expected == null or rendered.get_size() != expected.get_size():
		return area.get_area()
	if rendered.get_data() == expected.get_data():
		return 0
	var differing = 0
	for yy in range(area.position.y, area.end.y):
		for xx in range(area.position.x, area.end.x):
			if rendered.get_pixel(xx, yy) != expected.get_pixel(xx, yy):
				differing += 1
	return differing
