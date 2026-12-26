extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_engine_print/"
const SCREEN_SIZE = Vector2i(640, 480)
const PAGE_SIZE = Vector2i(8, 6)
const IMAGE_FILE = "page.png"
const TEXT_FILE = "page.txt"

class PrintScreen:
	extends TlcShellScreen

	var job = TlcPrintJob.new()
	var page: Image = null
	var style: TlcPrintStyle = null
	var directory = SAVE_DIRECTORY

	func enter() -> void:
		freezes_screens_below = true
		job.open_page(self, style, page, directory, IMAGE_FILE, "one\ntwo", TEXT_FILE)

	func on_hotspot(spot_name: String) -> void:
		job.on_hotspot(spot_name)

class CountingScreen:
	extends TlcShellScreen

	var ticks = 0

	func on_tick() -> void:
		ticks += 1

func run(runner: Node) -> void:
	_test_stamping(runner)
	_test_line(runner)
	_test_capture(runner)
	_test_capture_order(runner)
	_test_save(runner)
	_test_cancel(runner)
	_test_failed_save(runner)

static func _palette() -> PackedByteArray:
	var palette = PackedByteArray()
	palette.resize(256 * 3)
	for ii in 256:
		palette[ii * 3] = ii
		palette[ii * 3 + 1] = 255 - ii
		palette[ii * 3 + 2] = 7
	return palette

static func _indexed(values: Array, width: int) -> Image:
	var pixels = PackedByteArray()
	for value in values:
		pixels.append(maxi(value, 0))
		pixels.append(0 if value < 0 else 255)
	return Image.create_from_data(width, values.size() / width, false, Image.FORMAT_LA8, pixels)

static func _flat(size: Vector2i, ink: int) -> Image:
	var pixels = PackedByteArray()
	pixels.resize(size.x * size.y)
	pixels.fill(ink)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, pixels)

static func _inks(page: Image, row: int) -> Array:
	var inks: Array = []
	for column in page.get_width():
		var color = page.get_pixel(column, row)
		inks.append(-1 if color == Color.WHITE else color.r8)
	return inks

static func _sprite(image: Image, point: Vector2i, depth: int = 0) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.position = Vector2(point)
	sprite.z_index = depth
	return sprite

func _test_stamping(runner: Node) -> void:
	var source = _indexed([9, 1, -1, 3], 4)
	var page = TlcPrintPage.create(PAGE_SIZE, _palette())
	page.stamp_indexed(source, Rect2i(1, 0, 3, 1), Vector2i(2, 0))
	page.stamp_indexed(source, Rect2i(1, 0, 3, 1), Vector2i(2, 1), true)
	page.stamp_indexed(source, Rect2i(0, 0, 4, 1), Vector2i(-1, 2))
	page.clip = Rect2i(6, 0, 1, 6)
	page.stamp_indexed(source, Rect2i(0, 0, 4, 1), Vector2i(5, 3))
	var image = page.image()
	runner.assert_true(_inks(image, 0) == [-1, -1, 1, -1, 3, -1, -1, -1], "a print page takes a region and leaves its transparent pixels white")
	runner.assert_true(_inks(image, 1) == [-1, -1, 3, -1, 1, -1, -1, -1], "a print page mirrors a region in place")
	runner.assert_true(_inks(image, 2) == [1, -1, 3, -1, -1, -1, -1, -1], "a print page cuts a picture at its edge")
	runner.assert_true(_inks(image, 3) == [-1, -1, -1, -1, -1, -1, 1, -1], "a print page keeps to its clip")
	runner.assert_true(image.get_pixel(2, 0) == Color8(1, 254, 7), "a print page uses the palette colors")

func _test_line(runner: Node) -> void:
	var page = TlcPrintPage.create(Vector2i(20, 10), _palette())
	page.stamp_line(EngineTextTests.synthetic_font(), "AA", 5)
	var image = page.image()
	var inked = 0
	for row in 10:
		inked += _inks(image, row).count(0)
	runner.assert_true(inked == 2, "a print page writes a line in a bitmap font")

func _test_capture(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	stage.native_size = PAGE_SIZE
	stage.set_background_texture(ImageTexture.create_from_image(_flat(PAGE_SIZE, 20)))
	var holder = Node2D.new()
	holder.position = Vector2(2, 1)
	stage.actor_layer.add_child(holder)
	var cel = _sprite(_indexed([9, 1, -1, 3], 4), Vector2i(1, 0))
	cel.region_enabled = true
	cel.region_rect = Rect2(1, 0, 3, 1)
	cel.flip_h = true
	holder.add_child(cel)
	var hidden = Node2D.new()
	hidden.visible = false
	hidden.add_child(_sprite(_flat(PAGE_SIZE, 50), Vector2i.ZERO))
	stage.actor_layer.add_child(hidden)
	stage.text_layer.add_child(_sprite(_indexed([5], 1), Vector2i(0, 1)))
	var image = TlcPrintPage.capture_stage(stage, _palette())
	runner.assert_true(image.get_size() == PAGE_SIZE and _inks(image, 0) == [20, 20, 20, 20, 20, 20, 20, 20], "a captured stage has the stage size and its background")
	runner.assert_true(_inks(image, 1) == [5, 20, 20, 3, 20, 1, 20, 20], "a captured stage holds mirrored cels and text, and no hidden node")
	stage.free()

func _test_capture_order(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	stage.native_size = PAGE_SIZE
	stage.actor_layer.add_child(_sprite(_flat(Vector2i(3, 1), 30), Vector2i.ZERO, 2))
	stage.actor_layer.add_child(_sprite(_flat(Vector2i(4, 1), 31), Vector2i.ZERO, 1))
	stage.actor_layer.add_child(_sprite(_flat(Vector2i(2, 1), 32), Vector2i.ZERO, 2))
	stage.text_layer.add_child(_sprite(_flat(Vector2i(1, 1), 33), Vector2i.ZERO))
	var image = TlcPrintPage.capture_stage(stage, _palette())
	runner.assert_true(_inks(image, 0) == [33, 32, 30, 31, -1, -1, -1, -1], "a captured stage keeps the draw order")
	stage.free()

func _open(runner: Node, directory: String = SAVE_DIRECTORY) -> Dictionary:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	stage.native_size = SCREEN_SIZE
	stage.attach_clock(clock)
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	clock.pause()
	var below = CountingScreen.new()
	flow.goto(below)
	var screen = PrintScreen.new()
	screen.page = TlcPrintPage.create(PAGE_SIZE, _palette()).image()
	screen.style = TlcPrintStyle.create(EngineTextTests.synthetic_font())
	screen.directory = directory
	flow.push_overlay(screen)
	return {"flow": flow, "stage": stage, "clock": clock, "below": below, "screen": screen}

func _close(runner: Node, parts: Dictionary) -> void:
	parts.flow.close_all()
	parts.stage.detach_clock()
	for part in [parts.stage, parts.clock]:
		runner.remove_child(part)
		part.free()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_save(runner: Node) -> void:
	var parts = _open(runner)
	var job: TlcPrintJob = parts.screen.job
	parts.clock.step_ticks(3)
	runner.assert_true(job.is_open() and job.preview.texture.get_size() == Vector2(SCREEN_SIZE) and parts.below.ticks == 0, "a print preview on an overlay fills the screen and stops the one below")
	parts.flow.handle_input(EngineTestSupport.key_press(KEY_ENTER))
	var image = Image.load_from_file(SAVE_DIRECTORY.path_join(IMAGE_FILE))
	var text = FileAccess.get_file_as_string(SAVE_DIRECTORY.path_join(TEXT_FILE))
	runner.assert_true(job.saved and job.is_open() and image.get_size() == PAGE_SIZE and text == "one\r\ntwo", "Enter saves the page and its text and shows the message")
	parts.flow.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5)))
	runner.assert_true(not job.is_open(), "a press closes the message")
	_close(runner, parts)

func _test_cancel(runner: Node) -> void:
	var parts = _open(runner)
	var job: TlcPrintJob = parts.screen.job
	parts.flow.handle_input(EngineTestSupport.mouse_press(Vector2(5, 5)))
	runner.assert_true(job.is_open(), "a press beside the buttons keeps the preview")
	parts.flow.handle_input(EngineTestSupport.key_press(KEY_ESCAPE))
	runner.assert_true(not job.is_open() and not FileAccess.file_exists(SAVE_DIRECTORY.path_join(IMAGE_FILE)), "Escape closes the preview and writes nothing")
	_close(runner, parts)

func _test_failed_save(runner: Node) -> void:
	var parts = _open(runner)
	var job: TlcPrintJob = parts.screen.job
	job.image_file = ""
	job.text_file = ""
	job.page = Image.new()
	var written = job.save()
	runner.assert_true(not written and not job.saved and job.is_open(), "a page that cannot be written is not reported as saved")
	job.on_hotspot(TlcPrintPreview.BLOCK_SPOT)
	runner.assert_true(not job.is_open(), "the message of a failed save closes too")
	_close(runner, parts)
