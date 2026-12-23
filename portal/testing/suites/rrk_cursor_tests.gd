extends RefCounted

func run(runner: Node) -> void:
	_test_hot_spots(runner)
	_test_scale(runner)
	_test_pixels(runner)
	_test_set_and_restore(runner)

func _description(width: int, height: int, hot_x: int, hot_y: int, with_sequence: bool = true) -> Dictionary:
	var sequences = {}
	if with_sequence:
		sequences["HotSpot"] = {"placements": [{"frame": 0, "x": hot_x, "y": hot_y, "extra": 0, "flip": false}]}
	return {"cels": [{"atlas_x": 2, "atlas_y": 0, "width": width, "height": height}], "sequences": sequences}

func _image(width: int, height: int) -> Image:
	var image = Image.create(width + 2, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	image.set_pixel(2, 0, Color8(1, 0, 0, 255))
	image.set_pixel(3, 0, Color8(0, 0, 0, 0))
	return image

func _cursors() -> TlcCursors:
	var cursors = TlcCursors.new()
	RrkCursors.add_to(cursors, "east", _description(4, 3, 4, 1), _image(4, 3))
	RrkCursors.add_to(cursors, "hand", _description(5, 5, 0, 2), _image(5, 5))
	RrkCursors.add_to(cursors, "bare", _description(2, 2, 0, 0, false), _image(2, 2))
	return cursors

func _test_hot_spots(runner: Node) -> void:
	var cursors = _cursors()
	runner.assert_true(cursors.hot_spot("east") == Vector2i(4, 1), "hot spot comes from the HotSpot placement")
	runner.assert_true(cursors.hot_spot("hand") == Vector2i(0, 2), "a hot spot at the left edge is kept")
	runner.assert_true(cursors.hot_spot("bare") == Vector2i.ZERO, "missing sequence gives the origin")
	runner.assert_true(cursors.hot_spot("nope") == Vector2i.ZERO and not cursors.has_cursor("nope"), "unknown cursor is absent")
	runner.assert_true(cursors.cursor_size("east") == Vector2i(4, 3), "size is the first cel")

func _test_scale(runner: Node) -> void:
	var cursors = _cursors()
	cursors.window_scale = 2.4
	runner.assert_true(cursors.scale_steps() == 2 and cursors.scaled_hot_spot("east") == Vector2i(8, 2), "hot spot scales with the rounded window scale")
	cursors.window_scale = 0.3
	runner.assert_true(cursors.scale_steps() == 1, "scale never drops below one")
	cursors.window_scale = 3.0
	runner.assert_true(cursors.cursor_image("east").get_size() == Vector2i(12, 9), "image is enlarged by the scale")

func _test_pixels(runner: Node) -> void:
	var cursors = _cursors()
	var palette = PackedByteArray([0, 0, 0, 10, 20, 30])
	cursors.set_palette(palette)
	var image = cursors.cursor_image("east")
	runner.assert_true(image.get_pixel(0, 0) == Color8(10, 20, 30), "index maps through the palette")
	runner.assert_true(image.get_pixel(1, 0).a == 0.0, "transparent cel pixels stay transparent")

func _test_set_and_restore(runner: Node) -> void:
	var cursors = _cursors()
	cursors.set_cursor("hand")
	runner.assert_true(cursors.current_name == "hand", "set_cursor records the current cursor")
	cursors.set_cursor("nope")
	runner.assert_true(cursors.current_name == "hand", "unknown cursor is ignored")
	cursors.restore()
	runner.assert_true(cursors.current_name == "", "restore clears the current cursor")
