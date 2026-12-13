class_name Rr3InstructionDialog
extends TlcFormDialog

const GO_ON = "go_on"

var voice_sounds: Array = []

static func build(pack: TlcPack, palette_key: String, body: String, button_text: String, sounds: Array) -> Rr3InstructionDialog:
	var dialog = Rr3InstructionDialog.new()
	dialog.style = Rr3QuestionDialog.style_for(pack, palette_key)
	dialog.message_runs = [TlcTextBlock.text_run(body, dialog.style.text_ink)] as Array[TlcTextBlock.Run]
	dialog.freezes_screens_below = true
	dialog.voice_sounds = sounds
	dialog.add_button(GO_ON, button_text)
	return dialog

func enter() -> void:
	stop_sound()
	super()
	if not voice_sounds.is_empty():
		start_script(_speak)

func exit() -> void:
	stop_sound()
	super()

func _speak() -> void:
	for key in voice_sounds:
		if not await say_line(key):
			return
