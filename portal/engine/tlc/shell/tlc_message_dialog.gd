class_name TlcMessageDialog
extends TlcShellScreen

signal answered(accepted: bool)
signal close_requested

const OK_SPOT = "ok"
const CANCEL_SPOT = "cancel"

var box_key = ""
var box_layer = 0
var box_position = Vector2i.ZERO
var message_key = ""
var message_layer = 0
var message_position = Vector2i.ZERO
var ok_hotspot = Rect2i()
var cancel_hotspot = Rect2i()
var has_cancel = false
var box: TlcActor = null
var message: TlcActor = null
var _answered = false

func enter() -> void:
	box = create_still_actor(box_key, box_layer, box_position)
	message = create_still_actor(message_key, message_layer, message_position)
	if has_cancel:
		hotspots.add_rect(CANCEL_SPOT, cancel_hotspot)
	hotspots.add_rect(OK_SPOT, ok_hotspot)

func on_hotspot(spot_name: String) -> void:
	answer(spot_name == OK_SPOT)

func answer(accepted: bool) -> void:
	if _answered:
		return
	_answered = true
	hotspots.input_locked = true
	answered.emit(accepted)
	close_requested.emit()
