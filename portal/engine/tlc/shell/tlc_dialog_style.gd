class_name TlcDialogStyle
extends RefCounted

var font: TlcBitmapFont = null
var provider: TlcTextProvider = null
var panel_ink = 255
var border_ink = 0
var text_ink = 0
var button_ink = 255
var button_border_ink = 0
var button_text_ink = 0
var mark_ink = 0
var line_adjustment = TlcTextBlock.DEFAULT_LINE_ADJUSTMENT
var baseline_offset = -1
var panel_width = 360
var maximum_size = Vector2i(496, 372)
var padding = 16
var spacing = 12
var border = 2
var default_border = 4
var minimum_target = 32
var minimum_button_width = 80
var mark_size = 14
var mark_gap = 6

static func create(dialog_font: TlcBitmapFont) -> TlcDialogStyle:
	var style = TlcDialogStyle.new()
	style.font = dialog_font
	return style

static func create_with_provider(dialog_provider: TlcTextProvider) -> TlcDialogStyle:
	var style = TlcDialogStyle.new()
	style.provider = dialog_provider
	return style

func line_advance() -> int:
	var height = provider.line_height() if provider != null else font.line_height()
	return height - line_adjustment

func text_width(text: String) -> int:
	var widest = 0
	for line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
		widest = maxi(widest, provider.measure(line) if provider != null else font.measure(line))
	return widest

func block(runs: Array[TlcTextBlock.Run], width: int, point: Vector2i) -> TlcTextBlock:
	if provider != null:
		return provider.block(runs, width, point, line_adjustment, baseline_offset)
	return TlcTextBlock.create(font, runs, width, point, line_adjustment, baseline_offset)

func plain_block(text: String, ink: int, width: int, point: Vector2i, centered: bool = false) -> TlcTextBlock:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, ink, false, centered)]
	return block(runs, width, point)
