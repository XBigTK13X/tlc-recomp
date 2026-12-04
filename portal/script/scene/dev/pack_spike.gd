extends Control

static func init_container() -> Control:
	return Control.new()

const PACK_RESOURCE_PATH = "res://retail/rr1.tlczip"
const PACK_USER_COPY_PATH = "user://retail/rr1.tlczip"
const SCREENSHOT_ARGUMENT_PREFIX = "--spike-screenshot="
const QUIT_ARGUMENT = "--spike-quit"
const SCREENSHOT_DELAY_FRAMES = 30
const PALETTE_SHADER_CODE = """
shader_type canvas_item;
uniform sampler2D palette_texture : filter_nearest;
void fragment() {
	int palette_index = int(round(texture(TEXTURE, UV).r * 255.0));
	COLOR = vec4(texelFetch(palette_texture, ivec2(palette_index, 0), 0).rgb, 1.0);
}
"""

var _report_label: Label
var _picture: TextureRect
var _player: AudioStreamPlayer
var _report_lines = []
var _zip = ZIPReader.new()

func _ready() -> void:
	_build_layout()
	_run_spike()
	_schedule_screenshot()

func _exit_tree() -> void:
	_zip.close()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Portal.Scenes.goto(Portal.Scenes.FIRST_SCENE)

func _build_layout() -> void:
	var background = ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var row = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	_picture = TextureRect.new()
	_picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picture.size_flags_stretch_ratio = 3.0
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_picture)
	var side = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	_report_label = Label.new()
	_report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_report_label)
	var replay = Button.new()
	replay.text = "Replay sound"
	replay.custom_minimum_size = Vector2(0, 64)
	replay.pressed.connect(func(): _player.play())
	side.add_child(replay)
	var back = Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 64)
	back.pressed.connect(func(): Portal.Scenes.goto(Portal.Scenes.FIRST_SCENE))
	side.add_child(back)
	_player = AudioStreamPlayer.new()
	add_child(_player)

func _run_spike() -> void:
	var started_msec = Time.get_ticks_msec()
	_report("platform " + OS.get_name() + ", renderer " + RenderingServer.get_current_rendering_method())
	if not _open_pack():
		return
	var palette_texture = _check_palette()
	var background_image = _check_image(_background_entry(Rr1Assets.ENTRANCE_BACKGROUND), Image.FORMAT_L8, "background", 1)
	_check_image(_sheet_atlas_entry(Rr1Assets.WALK_UP_RABBIT), Image.FORMAT_LA8, "atlas", 2)
	if palette_texture != null and background_image != null:
		var material = ShaderMaterial.new()
		var shader = Shader.new()
		shader.code = PALETTE_SHADER_CODE
		material.shader = shader
		material.set_shader_parameter("palette_texture", palette_texture)
		_picture.material = material
		_picture.texture = ImageTexture.create_from_image(background_image)
	_check_sound()
	_report("spike finished in " + str(Time.get_ticks_msec() - started_msec) + " ms")

func _open_pack() -> bool:
	var started_msec = Time.get_ticks_msec()
	if not OS.has_feature("android"):
		var open_result = _zip.open(PACK_RESOURCE_PATH)
		if open_result == OK:
			_report("zip_source=res " + PACK_RESOURCE_PATH + " OK, " + str(_zip.get_files().size()) + " entries in " + str(Time.get_ticks_msec() - started_msec) + " ms")
			return true
		_report("zip_source=res FAILED (" + error_string(open_result) + "), trying user:// copy")
	if not _copy_pack_to_user():
		return false
	var user_open_result = _zip.open(PACK_USER_COPY_PATH)
	if user_open_result != OK:
		_report("FAIL user:// copy did not open (" + error_string(user_open_result) + ")")
		return false
	_report("zip_source=user " + PACK_USER_COPY_PATH + " OK, " + str(_zip.get_files().size()) + " entries in " + str(Time.get_ticks_msec() - started_msec) + " ms")
	return true

func _copy_pack_to_user() -> bool:
	var started_msec = Time.get_ticks_msec()
	var source_file = FileAccess.open(PACK_RESOURCE_PATH, FileAccess.READ)
	if source_file == null:
		_report("FAIL could not open " + PACK_RESOURCE_PATH + " (" + error_string(FileAccess.get_open_error()) + ")")
		return false
	var source_length = source_file.get_length()
	if FileAccess.file_exists(PACK_USER_COPY_PATH):
		var existing_file = FileAccess.open(PACK_USER_COPY_PATH, FileAccess.READ)
		var existing_length = existing_file.get_length()
		existing_file.close()
		if existing_length == source_length:
			_report("pack copy already present (" + str(source_length) + " bytes)")
			return true
	var pack_bytes = source_file.get_buffer(source_length)
	source_file.close()
	DirAccess.make_dir_recursive_absolute(PACK_USER_COPY_PATH.get_base_dir())
	var copy_file = FileAccess.open(PACK_USER_COPY_PATH, FileAccess.WRITE)
	copy_file.store_buffer(pack_bytes)
	copy_file.close()
	_report("pack copied to user:// (" + str(source_length) + " bytes) in " + str(Time.get_ticks_msec() - started_msec) + " ms")
	return true

func _check_palette() -> ImageTexture:
	var entry = "palettes/" + _resource_id(Rr1Assets.ENTRANCE_PALETTE) + ".pal"
	var palette_bytes = _zip.read_file(entry)
	if palette_bytes.size() != 768:
		_report("FAIL palette " + entry + " has " + str(palette_bytes.size()) + " bytes")
		return null
	var palette_image = Image.create_from_data(256, 1, false, Image.FORMAT_RGB8, palette_bytes)
	_report("palette " + entry + " OK, entry 10 = " + str(palette_image.get_pixel(10, 0) * 255.0))
	return ImageTexture.create_from_image(palette_image)

func _check_image(entry: String, expected_format: Image.Format, label: String, bytes_per_pixel: int) -> Image:
	var png_bytes = _zip.read_file(entry)
	var image = Image.new()
	var load_result = image.load_png_from_buffer(png_bytes)
	if load_result != OK:
		_report("FAIL " + label + " " + entry + " load_png_from_buffer " + error_string(load_result))
		return null
	var format_ok = image.get_format() == expected_format
	var size_ok = image.get_data().size() == image.get_width() * image.get_height() * bytes_per_pixel
	var verdict = "OK" if format_ok and size_ok else "FAIL"
	_report(verdict + " " + label + " " + entry + " " + str(image.get_width()) + "x" + str(image.get_height()) + " format=" + _format_name(image.get_format()) + " sha256=" + _sha256(image.get_data()))
	return image

func _check_sound() -> void:
	var entry = "sounds/" + _resource_id_path(Rr1Assets.WALK_UP_SPEECH) + ".wav"
	var stream = AudioStreamWAV.load_from_buffer(_zip.read_file(entry))
	if stream == null:
		_report("FAIL sound " + entry + " did not load")
		return
	var bits = "8-bit" if stream.format == AudioStreamWAV.FORMAT_8_BITS else "format " + str(stream.format)
	_report("sound " + entry + " " + bits + " " + str(stream.mix_rate) + " Hz stereo=" + str(stream.stereo) + " length=" + str(snappedf(stream.get_length(), 0.01)) + " s")
	_player.stream = stream
	_player.play()
	_report("sound playing=" + str(_player.playing))

func _schedule_screenshot() -> void:
	var screenshot_path = ""
	for argument in Portal.command_line_arguments():
		if argument.begins_with(SCREENSHOT_ARGUMENT_PREFIX):
			screenshot_path = argument.trim_prefix(SCREENSHOT_ARGUMENT_PREFIX)
	if screenshot_path == "":
		return
	for frame_index in SCREENSHOT_DELAY_FRAMES:
		await get_tree().process_frame
	var save_result = get_viewport().get_texture().get_image().save_png(screenshot_path)
	_report("screenshot " + screenshot_path + " " + error_string(save_result))
	if Portal.command_line_arguments().has(QUIT_ARGUMENT):
		Portal.request_quit("spike_done", 0 if save_result == OK else 1)

func _background_entry(key: String) -> String:
	return "backgrounds/" + _resource_id_path(key) + ".png"

func _sheet_atlas_entry(key: String) -> String:
	return "sheets/" + _resource_id_path(key) + ".png"

func _resource_id(key: String) -> String:
	return key.get_slice(":", 1)

func _resource_id_path(key: String) -> String:
	return key.get_slice(":", 0) + "/" + key.get_slice(":", 1)

func _format_name(format: Image.Format) -> String:
	match format:
		Image.FORMAT_L8:
			return "L8"
		Image.FORMAT_LA8:
			return "LA8"
	return str(format)

func _sha256(data: PackedByteArray) -> String:
	var context = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish().hex_encode()

func _report(line: String) -> void:
	Portal.Log.info("SPIKE " + line)
	_report_lines.append(line)
	_report_label.text = "\n".join(_report_lines)
