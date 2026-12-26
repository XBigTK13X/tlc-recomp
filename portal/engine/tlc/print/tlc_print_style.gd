class_name TlcPrintStyle
extends RefCounted

var font = null
var save_label = "Save"
var cancel_label = "Cancel"
var saved_message = "Saved"
var failed_message = "Not saved"
var page_rect = Rect2i(120, 20, 400, 360)
var save_rect = Rect2i(150, 410, 140, 36)
var cancel_rect = Rect2i(350, 410, 140, 36)
var message_size = Vector2i(200, 40)
var backdrop = Color(0.25, 0.25, 0.25)
var button = Color(1, 1, 1)
var border = Color(0, 0, 0)

static func create(style_font) -> TlcPrintStyle:
	var style = TlcPrintStyle.new()
	style.font = style_font
	return style
