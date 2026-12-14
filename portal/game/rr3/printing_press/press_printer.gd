class_name Rr3PressPrinter
extends RefCounted

const DIRECTORY_NAME = "newspaper"
const IMAGE_FILE = "newspaper.png"
const TEXT_FILE = "newspaper.txt"
const CHANNELS = 2
const OPAQUE = 255
const WHITE = 255
const BLACK = 0
const PREVIEW_DARK_COVERAGE = 0.25
const RULE_X = Rr3PressRules.PAGE_WIDTH + Rr3PressRules.COLUMN_MARGIN
const HEADLESS_DISPLAY = "headless"
const DESKTOP_SYSTEM = "Linux"

static func compose(rules: Rr3PressRules, font: TlcBitmapFont, pictures: Dictionary) -> Image:
	var size = Vector2i(Rr3PressRules.PRINT_WIDTH, Rr3PressRules.PRINT_HEIGHT)
	var page = PackedByteArray()
	page.resize(size.x * size.y)
	page.fill(WHITE)
	var atlases: Dictionary = {}
	for placed in rules.print_rows():
		var entry: Rr3PressRow = rules.rows[placed.row]
		if entry.kind == Rr3PressRow.Kind.TEXT:
			_stamp_text(page, size, font, entry.text, placed.position)
			continue
		var picture: Dictionary = pictures[entry.picture]
		var sheet: TlcAnimationSheet = picture[Rr3PressPageView.SHEET]
		if not atlases.has(sheet):
			atlases[sheet] = sheet.atlas_texture.get_image()
			assert(atlases[sheet].get_format() == Image.FORMAT_LA8)
		_stamp(page, size, atlases[sheet], sheet.cel_regions[picture[Rr3PressPageView.CEL]], placed.position + Vector2i(0, placed.shift))
	for row in range(Rr3PressRules.RULE_TOP, size.y):
		page[row * size.x + RULE_X] = BLACK
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, page)

static func is_dark(page: Image, point: Vector2i) -> bool:
	return page.get_pixelv(point).r < 0.5

static func create_preview(page: Image, pack: TlcPack, save_label: String, cancel_label: String) -> Node2D:
	var preview = Node2D.new()
	preview.use_parent_material = true
	preview.add_child(TlcInkRect.create(Rr3Assets.PRESS_SCREEN_RECT, Rr3Assets.PRESS_PANEL_INK, true))
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.use_parent_material = true
	sprite.texture = ImageTexture.create_from_image(_reduced(page, Rr3Assets.PRESS_PREVIEW_PAGE_RECT.size))
	sprite.position = Vector2(Rr3Assets.PRESS_PREVIEW_PAGE_RECT.position)
	preview.add_child(sprite)
	_add_button(preview, pack, Rr3Assets.PRESS_PREVIEW_SAVE_RECT, save_label)
	_add_button(preview, pack, Rr3Assets.PRESS_PREVIEW_CANCEL_RECT, cancel_label)
	return preview

static func directory_for(save_directory: String, profile_name: String) -> String:
	return save_directory.path_join(DIRECTORY_NAME).path_join(profile_name.validate_filename())

static func write_image(page: Image, directory: String) -> bool:
	DirAccess.make_dir_recursive_absolute(directory)
	return page.save_png(directory.path_join(IMAGE_FILE)) == OK

static func write_text(text: String, directory: String) -> bool:
	DirAccess.make_dir_recursive_absolute(directory)
	var file = FileAccess.open(directory.path_join(TEXT_FILE), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true

static func open_folder(directory: String) -> void:
	if OS.get_name() == DESKTOP_SYSTEM and DisplayServer.get_name() != HEADLESS_DISPLAY:
		OS.shell_open(ProjectSettings.globalize_path(directory))

static func _stamp_text(page: PackedByteArray, size: Vector2i, font: TlcBitmapFont, text: String, position: Vector2i) -> void:
	var pen_x = position.x
	var baseline = position.y + Rr3Assets.PRESS_TEXT_BASELINE
	for run in Rr3PressPageView.text_runs(text):
		var rendered = font.rendered_text(run.text, Rr3Assets.PRESS_TEXT_INK, run.underline)
		_stamp(page, size, rendered.image, Rect2i(Vector2i.ZERO, rendered.size()), Vector2i(pen_x, baseline) - rendered.anchor)
		pen_x += rendered.measured_width

static func _stamp(page: PackedByteArray, size: Vector2i, source: Image, region: Rect2i, point: Vector2i) -> void:
	var pixels = source.get_data()
	var source_width = source.get_width()
	var target = Rect2i(point, region.size).intersection(Rect2i(Vector2i.ZERO, size))
	var shift = region.position - point
	for row in range(target.position.y, target.end.y):
		for column in range(target.position.x, target.end.x):
			var offset = ((row + shift.y) * source_width + column + shift.x) * CHANNELS
			if pixels[offset] == Rr3Assets.PRESS_TEXT_INK and pixels[offset + 1] == OPAQUE:
				page[row * size.x + column] = BLACK

static func _reduced(page: Image, target: Vector2i) -> Image:
	var size = page.get_size()
	var source = page.get_data()
	var dark = PackedInt32Array()
	dark.resize(target.x * target.y)
	var total = PackedInt32Array()
	total.resize(target.x * target.y)
	for row in size.y:
		var target_row = row * target.y / size.y * target.x
		for column in size.x:
			var cell = target_row + column * target.x / size.x
			total[cell] += 1
			if source[row * size.x + column] == BLACK:
				dark[cell] += 1
	var pixels = PackedByteArray()
	pixels.resize(target.x * target.y * CHANNELS)
	for cell in total.size():
		pixels[cell * CHANNELS] = Rr3Assets.PRESS_TEXT_INK if dark[cell] > total[cell] * PREVIEW_DARK_COVERAGE else Rr3Assets.PRESS_PAPER_INK
		pixels[cell * CHANNELS + 1] = OPAQUE
	return Image.create_from_data(target.x, target.y, false, Image.FORMAT_LA8, pixels)

static func _add_button(preview: Node2D, pack: TlcPack, box: Rect2i, label: String) -> void:
	preview.add_child(TlcInkRect.create(box, Rr3Assets.PRESS_PAPER_INK, true))
	preview.add_child(TlcInkRect.create(box, Rr3Assets.PRESS_TEXT_INK, false))
	var font = pack.font(Rr3Assets.FONT)
	var point = Vector2i(box.get_center().x, box.position.y + (box.size.y - font.line_height()) / 2 + font.ascent())
	preview.add_child(TlcTextLabel.create(font, label, Rr3Assets.PRESS_TEXT_INK, point, TlcTextLabel.Alignment.CENTER))
