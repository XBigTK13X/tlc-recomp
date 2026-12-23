class_name TlcPack
extends RefCounted

const SUPPORTED_FORMAT_VERSION = 1
const MANIFEST_ENTRY = "manifest.json"
const TABLES_ENTRY = "data/tables.json"
const TEXTS_ENTRY = "data/texts.json"
const PALETTE_BYTE_COUNT = 768
const KIND_PALETTES = "palettes"
const KIND_BACKGROUNDS = "backgrounds"
const KIND_SHEETS = "sheets"
const KIND_SOUNDS = "sounds"
const KIND_FONTS = "fonts"
const FONT_FILE_EXTENSION = ".ttf"
const RIFF_ALIGNMENT = 2
const RIFF_SIZE_OFFSET = 4
const RIFF_HEADER_SIZE = 8

var path = ""
var cache_directory = "user://cache/"
var _zip: ZIPReader = null
var _manifest: Dictionary = {}
var _entries: Dictionary = {}
var _keys_by_kind: Dictionary = {}
var _palette_textures: Dictionary = {}
var _background_textures: Dictionary = {}
var _sheets: Dictionary = {}
var _sounds: Dictionary = {}
var _fonts: Dictionary = {}
var _font_files: Dictionary = {}
var _tables: Dictionary = {}
var _texts: Dictionary = {}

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

func cache_entry(entry: String) -> String:
	if not is_open() or not has_entry(entry):
		return ""
	var cached_path = cache_directory.path_join(game_id()).path_join(entry)
	var entry_bytes = read_entry(entry)
	if FileAccess.file_exists(cached_path) and FileAccess.get_file_as_bytes(cached_path) == entry_bytes:
		return cached_path
	DirAccess.make_dir_recursive_absolute(cached_path.get_base_dir())
	var cached_file = FileAccess.open(cached_path, FileAccess.WRITE)
	if cached_file == null:
		return ""
	cached_file.store_buffer(entry_bytes)
	cached_file.close()
	return cached_path

func keys(kind: String) -> Array:
	return _keys_by_kind.get(kind, [])

func has(key: String) -> bool:
	for kind in _keys_by_kind:
		if _keys_by_kind[kind].has(key):
			return true
	return false

func palette_bytes(key: String) -> PackedByteArray:
	var palette_data = read_entry(palette_entry(key))
	if palette_data.is_empty():
		palette_data = read_entry(resource_entry(KIND_PALETTES, key, ".pal"))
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
	var image = _read_png(background_entry(key))
	if image == null or image.get_format() != Image.FORMAT_L8:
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

func sheet(key: String) -> TlcAnimationSheet:
	if _sheets.has(key):
		return _sheets[key]
	var description = _read_json(resource_entry(KIND_SHEETS, key, ".json"))
	var atlas_image = _read_png(resource_entry(KIND_SHEETS, key, ".png"))
	if not description is Dictionary or atlas_image == null or atlas_image.get_format() != Image.FORMAT_LA8:
		return null
	var loaded_sheet = TlcAnimationSheet.from_pack_data(key, description, atlas_image)
	_sheets[key] = loaded_sheet
	return loaded_sheet

func sound(key: String) -> AudioStreamWAV:
	if _sounds.has(key):
		return _sounds[key]
	var wave_bytes = read_entry(resource_entry(KIND_SOUNDS, key, ".wav"))
	if wave_bytes.is_empty():
		return null
	var stream = AudioStreamWAV.load_from_buffer(padded_riff(wave_bytes))
	if stream == null:
		return null
	_sounds[key] = stream
	return stream

func font(key: String) -> TlcBitmapFont:
	if _fonts.has(key):
		return _fonts[key]
	var description = _read_json(resource_entry(KIND_FONTS, key, ".json"))
	var atlas_image = _read_png(resource_entry(KIND_FONTS, key, ".png"))
	if not description is Dictionary or atlas_image == null or atlas_image.get_format() != Image.FORMAT_L8:
		return null
	var loaded_font = TlcBitmapFont.from_pack_data(key, description, atlas_image)
	_fonts[key] = loaded_font
	return loaded_font

func font_file(key: String) -> FontFile:
	if _font_files.has(key):
		return _font_files[key]
	var loaded = font_file_from_bytes(read_entry(font_file_entry(key)))
	if loaded != null:
		_font_files[key] = loaded
	return loaded

static func font_file_entry(key: String) -> String:
	return KIND_FONTS + "/" + key + FONT_FILE_EXTENSION

static func font_file_from_bytes(font_bytes: PackedByteArray) -> FontFile:
	if font_bytes.is_empty():
		return null
	var loaded = FontFile.new()
	loaded.data = font_bytes
	loaded.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	loaded.hinting = TextServer.HINTING_LIGHT
	loaded.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	loaded.generate_mipmaps = false
	if loaded.get_supported_chars().is_empty():
		return null
	return loaded

func tables() -> Dictionary:
	if _tables.is_empty():
		var parsed = _read_json(TABLES_ENTRY)
		if parsed is Dictionary:
			_tables = parsed
	return _tables

func text(key: String) -> String:
	if _texts.is_empty():
		var parsed = _read_json(TEXTS_ENTRY)
		if parsed is Dictionary:
			_texts = parsed
	var entry = _texts.get(key, {})
	return str(entry.get("text", "")) if entry is Dictionary else ""

func close() -> void:
	_palette_textures.clear()
	_background_textures.clear()
	_sheets.clear()
	_sounds.clear()
	_fonts.clear()
	_font_files.clear()
	_tables = {}
	_texts = {}
	_entries.clear()
	_keys_by_kind.clear()
	if _zip != null:
		_zip.close()
		_zip = null

static func padded_riff(wave_bytes: PackedByteArray) -> PackedByteArray:
	if wave_bytes.size() % RIFF_ALIGNMENT == 0 or wave_bytes.size() < RIFF_HEADER_SIZE:
		return wave_bytes
	var padded = wave_bytes.duplicate()
	padded.append(0)
	padded.encode_u32(RIFF_SIZE_OFFSET, padded.size() - RIFF_HEADER_SIZE)
	return padded

static func palette_entry(key: String) -> String:
	return KIND_PALETTES + "/" + key.get_slice(":", 1) + ".pal"

static func background_entry(key: String) -> String:
	return resource_entry(KIND_BACKGROUNDS, key, ".png")

static func resource_entry(kind: String, key: String, extension: String) -> String:
	if not key.contains(":"):
		return kind + "/" + key + extension
	return kind + "/" + key.get_slice(":", 0) + "/" + key.get_slice(":", 1) + extension

func _read_png(entry: String) -> Image:
	var png_bytes = read_entry(entry)
	if png_bytes.is_empty():
		return null
	var image = Image.new()
	if image.load_png_from_buffer(png_bytes) != OK:
		return null
	return image

func _read_json(entry: String) -> Variant:
	var json_bytes = read_entry(entry)
	if json_bytes.is_empty():
		return null
	return JSON.parse_string(json_bytes.get_string_from_utf8())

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
	_index_keys()
	return true

func _index_keys() -> void:
	var extensions = {KIND_BACKGROUNDS: "png", KIND_SHEETS: "json", KIND_SOUNDS: "wav", KIND_FONTS: "json"}
	var palette_ids: Array = []
	for kind in extensions:
		_keys_by_kind[kind] = []
	_keys_by_kind[KIND_PALETTES] = []
	for entry in _entries:
		var parts = entry.split("/")
		if parts.size() == 2 and parts[0] == KIND_PALETTES and parts[1].get_extension() == "pal":
			palette_ids.append(parts[1].get_basename())
		elif parts.size() == 3 and parts[0] == KIND_PALETTES and parts[2].get_extension() == "pal":
			_keys_by_kind[KIND_PALETTES].append(parts[1] + ":" + parts[2].get_basename())
		elif parts.size() == 3 and extensions.has(parts[0]) and parts[2].get_extension() == extensions[parts[0]]:
			_keys_by_kind[parts[0]].append(parts[1] + ":" + parts[2].get_basename())
		elif parts.size() == 2 and extensions.has(parts[0]) and parts[1].get_extension() == extensions[parts[0]]:
			_keys_by_kind[parts[0]].append(parts[1].get_basename())
	for palette_id in palette_ids:
		var palette_key = palette_id
		for background_key in _keys_by_kind[KIND_BACKGROUNDS]:
			if background_key.get_slice(":", 1) == palette_id:
				palette_key = background_key
		_keys_by_kind[KIND_PALETTES].append(palette_key)
	for kind in _keys_by_kind:
		_keys_by_kind[kind].sort()
