class_name Rr3QuestionDialog
extends RefCounted

const YES = "yes"
const NO = "no"
const CANCEL = "cancel"
const OK = "ok"
const LABELS = {YES: "Yes", NO: "No", CANCEL: "Cancel", OK: "OK"}

static func style_for(pack: TlcPack, palette_key: String) -> TlcDialogStyle:
	var style = TlcDialogStyle.create(pack.font(Rr3Assets.FONT))
	var light = Rr3Screen.extreme_ink(pack, palette_key, true)
	var dark = Rr3Screen.extreme_ink(pack, palette_key, false)
	style.panel_ink = light
	style.button_ink = light
	style.border_ink = dark
	style.text_ink = dark
	style.button_border_ink = dark
	style.button_text_ink = dark
	style.mark_ink = dark
	return style

static func create(pack: TlcPack, palette_key: String, message: String, buttons: Array, cancel_button: String) -> TlcFormDialog:
	var style = style_for(pack, palette_key)
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(message, style.text_ink, false, true)]
	var dialog = TlcFormDialog.create(style, runs)
	for button_name in buttons:
		dialog.add_button(button_name, LABELS[button_name])
	dialog.default_button = buttons[0]
	dialog.cancel_button = cancel_button
	return dialog
