class_name TlcBitmapFont
extends RefCounted

const NEWLINE = 10
const NEWLINE_MEASURE = 1000

var key = ""
var metrics: Dictionary = {}
var glyphs: Array = []
var atlas_image: Image
var _rendered: Dictionary = {}

static func from_pack_data(font_key: String, description: Dictionary, image: Image) -> TlcBitmapFont:
	var font = TlcBitmapFont.new()
	font.key = font_key
	font.metrics = description.metrics
	font.glyphs = description.glyphs
	font.atlas_image = image
	return font

static func character_codes(text: String) -> PackedInt32Array:
	var codes = PackedInt32Array()
	for ii in text.length():
		codes.append(text.unicode_at(ii))
	return codes

func glyph_count() -> int:
	return glyphs.size()

func line_height() -> int:
	return int(metrics.rect_height)

func ascent() -> int:
	return int(metrics.ascent)

func descent() -> int:
	return int(metrics.descent)

func kern_max() -> int:
	return int(metrics.kern_max)

func glyph_for(code: int) -> Dictionary:
	var glyph_index = code - int(metrics.first_char)
	if glyph_index >= 0 and glyph_index < glyphs.size() and not glyphs[glyph_index].missing:
		return glyphs[glyph_index]
	return glyphs[int(metrics.fallback_code) - int(metrics.first_char)]

func measure(text: String) -> int:
	var width = 0
	for code in character_codes(text):
		if code == NEWLINE:
			width += NEWLINE_MEASURE
		else:
			width += int(glyph_for(code).advance)
	return width

func rendered_text(text: String, ink: int, underline: bool) -> TlcRenderedText:
	var cache_key = [text, ink, underline]
	if not _rendered.has(cache_key):
		_rendered[cache_key] = TlcRenderedText.render(self, text, ink, underline)
	return _rendered[cache_key]

func cached_text_count() -> int:
	return _rendered.size()

func clear_cache() -> void:
	_rendered.clear()
