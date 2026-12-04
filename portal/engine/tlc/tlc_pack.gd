class_name TlcPack
extends RefCounted

const SUPPORTED_FORMAT_VERSION = 1
const MANIFEST_ENTRY = "manifest.json"
const PALETTE_BYTE_COUNT = 768

var path = ""
var _zip: ZIPReader = null
var _manifest: Dictionary = {}
var _entries: Dictionary = {}
var _palette_textures: Dictionary = {}
var _background_textures: Dictionary = {}

static func open_path(pack_path: String) -> TlcPack:
	var pack = TlcPack.new()
	if pack._open(pack_path):
		return pack
	return null

func is_open() -> bool:
	return _zip != null

func manifest() -> Dictionary:
	return _manifest

func format_version() -> int:
	return int(_manifest.get("format_version", -1))

func game_id() -> String:
	return str(_manifest.get("game_id", ""))

func has_entry(entry: String) -> bool:
	return _entries.has(entry)

func read_entry(entry: String) -> PackedByteArray:
	if not is_open() or not has_entry(entry):
		return PackedByteArray()
	return _zip.read_file(entry)

func palette_bytes(key: String) -> PackedByteArray:
	var palette_data = read_entry(palette_entry(key))
	if palette_data.size() != PALETTE_BYTE_COUNT:
		return PackedByteArray()
	return palette_data

func palette_texture(key: String) -> ImageTexture:
	if _palette_textures.has(key):
		return _palette_textures[key]
	var palette_data = palette_bytes(key)
	if palette_data.is_empty():
		return null
	var texture = ImageTexture.create_from_image(Image.create_from_data(256, 1, false, Image.FORMAT_RGB8, palette_data))
	_palette_textures[key] = texture
	return texture

func background_image(key: String) -> Image:
	var png_bytes = read_entry(background_entry(key))
	if png_bytes.is_empty():
		return null
	var image = Image.new()
	if image.load_png_from_buffer(png_bytes) != OK or image.get_format() != Image.FORMAT_L8:
		return null
	return image

func background_texture(key: String) -> ImageTexture:
	if _background_textures.has(key):
		return _background_textures[key]
	var image = background_image(key)
	if image == null:
		return null
	var texture = ImageTexture.create_from_image(image)
	_background_textures[key] = texture
	return texture

func background_in_palette_colors(background_key: String, palette_key: String) -> Image:
	var index_image = background_image(background_key)
	var palette_data = palette_bytes(palette_key)
	if index_image == null or palette_data.is_empty():
		return null
	var indices = index_image.get_data()
	var colors = PackedByteArray()
	colors.resize(indices.size() * 3)
	for pixel_index in indices.size():
		var palette_offset = indices[pixel_index] * 3
		colors[pixel_index * 3] = palette_data[palette_offset]
		colors[pixel_index * 3 + 1] = palette_data[palette_offset + 1]
		colors[pixel_index * 3 + 2] = palette_data[palette_offset + 2]
	return Image.create_from_data(index_image.get_width(), index_image.get_height(), false, Image.FORMAT_RGB8, colors)

func close() -> void:
	_palette_textures.clear()
	_background_textures.clear()
	_entries.clear()
	if _zip != null:
		_zip.close()
		_zip = null

static func palette_entry(key: String) -> String:
	return "palettes/" + key.get_slice(":", 1) + ".pal"

static func background_entry(key: String) -> String:
	return "backgrounds/" + key.get_slice(":", 0) + "/" + key.get_slice(":", 1) + ".png"

func _open(pack_path: String) -> bool:
	path = pack_path
	var reader = ZIPReader.new()
	if reader.open(pack_path) != OK:
		return false
	_zip = reader
	for entry in _zip.get_files():
		_entries[entry] = true
	if not has_entry(MANIFEST_ENTRY):
		close()
		return false
	var parsed = JSON.parse_string(_zip.read_file(MANIFEST_ENTRY).get_string_from_utf8())
	if not parsed is Dictionary:
		close()
		return false
	_manifest = parsed
	return true
