extends TlcMessageDialog

var _declining = false

func _init() -> void:
	box_layer = Rr2Assets.DIALOG_BOX_LAYER
	box_position = Rr2Assets.DIALOG_BOX_POSITION
	message_layer = Rr2Assets.DIALOG_MESSAGE_LAYER
	message_position = Rr2Assets.DIALOG_MESSAGE_POSITION
	ok_hotspot = Rr2Assets.DIALOG_OK_HOTSPOT
	cancel_hotspot = Rr2Assets.DIALOG_CANCEL_HOTSPOT

func enter() -> void:
	box_key = Rr2Assets.DIALOG_CANCEL_AND_OK_BUTTONS if has_cancel else Rr2Assets.DIALOG_OK_BUTTON
	super()

func on_hotspot(spot_name: String) -> void:
	if _declining:
		return
	if spot_name == CANCEL_SPOT:
		_cancel()
	else:
		answer(true)

func on_key(keycode: Key) -> void:
	if has_cancel and not _declining and (keycode == KEY_ENTER or keycode == KEY_KP_ENTER):
		answer(true)

func _cancel() -> void:
	_declining = true
	hotspots.input_locked = true
	stop_sound()
	if not await say_line(Rr2Assets.DIALOG_CANCEL_SPEECH):
		return
	answer(false)
