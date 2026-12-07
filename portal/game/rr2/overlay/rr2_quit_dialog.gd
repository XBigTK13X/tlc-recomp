extends TlcQuitDialog

var uses_sign_in_art = false

func _init() -> void:
	box_key = Rr2Assets.QUIT_BOX
	box_layer = Rr2Assets.QUIT_BOX_LAYER
	box_position = Rr2Assets.QUIT_BOX_POSITION
	question_key = Rr2Assets.QUIT_QUESTION
	question_layer = Rr2Assets.QUIT_CONTENT_LAYER
	question_position = Rr2Assets.QUIT_QUESTION_POSITION
	yes_button_position = Rr2Assets.QUIT_YES_BUTTON_POSITION
	no_button_position = Rr2Assets.QUIT_NO_BUTTON_POSITION
	yes_hotspot = Rr2Assets.QUIT_YES_HOTSPOT
	no_hotspot = Rr2Assets.QUIT_NO_HOTSPOT
	question_line = Rr2Assets.QUIT_QUESTION_SPEECH
	goodbye_line = Rr2Assets.QUIT_GOODBYE_SPEECH

func enter() -> void:
	yes_button_key = Rr2Assets.QUIT_SIGN_IN_YES_BUTTON if uses_sign_in_art else Rr2Assets.QUIT_YES_BUTTON
	no_button_key = Rr2Assets.QUIT_SIGN_IN_NO_BUTTON if uses_sign_in_art else Rr2Assets.QUIT_NO_BUTTON
	super()

func _decline() -> void:
	if not await say_line(Rr2Assets.QUIT_DECLINED_SPEECH):
		return
	close_requested.emit()
