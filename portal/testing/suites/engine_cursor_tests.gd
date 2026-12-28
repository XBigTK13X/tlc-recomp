extends RefCounted

func run(runner: Node) -> void:
	_test_gray_cursor(runner)
	_test_hot_spot_outside_art(runner)
	_test_hide_show_restore(runner)
	_test_host_stop(runner)

func _cursors() -> TlcCursors:
	var image = Image.create(3, 2, false, Image.FORMAT_LA8)
	image.fill(Color(0, 0, 0, 0))
	image.set_pixel(0, 0, Color(0, 0, 0, 1))
	image.set_pixel(1, 0, Color(1, 1, 1, 1))
	var cursors = TlcCursors.new()
	cursors.add_cursor("gray", image, Rect2i(0, 0, 3, 2), Vector2i(2, 1))
	return cursors

func _test_gray_cursor(runner: Node) -> void:
	var cursors = _cursors()
	var image = cursors.cursor_image("gray")
	runner.assert_true(image.get_pixel(0, 0) == Color(0, 0, 0, 1) and image.get_pixel(1, 0) == Color(1, 1, 1, 1), "without a palette a gray cursor keeps its own colors")
	runner.assert_true(image.get_pixel(2, 0).a == 0.0, "transparent gray pixels stay transparent")
	runner.assert_true(cursors.hot_spot("gray") == Vector2i(2, 1) and cursors.cursor_size("gray") == Vector2i(3, 2), "hot spot and size come from the arguments")

func _test_hot_spot_outside_art(runner: Node) -> void:
	var cursors = _cursors()
	var source = Image.create(3, 2, false, Image.FORMAT_LA8)
	source.fill(Color(1, 1, 1, 1))
	cursors.add_cursor("outside", source, Rect2i(0, 0, 3, 2), Vector2i(4, 1))
	for scale_factor in [1.0, 2.0]:
		cursors.set_window_scale(scale_factor)
		var image = cursors.cursor_image("outside")
		var hot_point = cursors.scaled_hot_spot("outside")
		runner.assert_true(Rect2i(Vector2i.ZERO, image.get_size()).has_point(hot_point), "the cursor image covers a hot spot past its art at scale %s" % scale_factor)
		runner.assert_true(image.get_pixelv(hot_point).a == 0.0, "the added cursor area is transparent at scale %s" % scale_factor)

func _test_hide_show_restore(runner: Node) -> void:
	var cursors = _cursors()
	cursors.hide_cursor()
	runner.assert_true(cursors.is_hidden, "hide_cursor hides")
	cursors.set_cursor("gray")
	runner.assert_true(cursors.is_hidden and cursors.current_name == "gray", "choosing a cursor keeps it hidden")
	cursors.show_cursor()
	runner.assert_true(not cursors.is_hidden and cursors.current_name == "gray", "show_cursor keeps the chosen cursor")
	cursors.hide_cursor()
	cursors.set_outside_game(true)
	runner.assert_true(cursors.pointer_shown(), "a hidden cursor shows outside the game picture")
	cursors.set_outside_game(false)
	runner.assert_true(not cursors.pointer_shown(), "the cursor hides again inside the game picture")
	cursors.restore()
	runner.assert_true(not cursors.is_hidden and cursors.current_name == "", "restore shows and clears")

func _test_host_stop(runner: Node) -> void:
	var stage = SubViewport.new()
	var host = TlcGameHost.new("engine_cursor_test", null, stage, Vector2i(640, 480))
	runner.add_child(host)
	var cursors = host.use_cursors()
	runner.assert_true(host.use_cursors() == cursors, "the host keeps one set of cursors")
	cursors.hide_cursor()
	host.stop()
	runner.assert_true(not cursors.is_hidden, "leaving the game shows the cursor again")
	host.free()
	stage.free()
