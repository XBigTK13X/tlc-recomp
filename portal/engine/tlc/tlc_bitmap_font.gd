class_name TlcBitmapFont
extends RefCounted

var key = ""
var metrics: Dictionary = {}
var glyphs: Array = []
var atlas_image: Image

static func from_pack_data(font_key: String, description: Dictionary, image: Image) -> TlcBitmapFont:
	var font = TlcBitmapFont.new()
	font.key = font_key
	font.metrics = description.metrics
	font.glyphs = description.glyphs
	font.atlas_image = image
	return font

func glyph_count() -> int:
	return glyphs.size()

func line_height() -> int:
	return int(metrics.rect_height)
