extends RefCounted

func run(runner: Node) -> void:
	_test_hot_spots(runner)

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
