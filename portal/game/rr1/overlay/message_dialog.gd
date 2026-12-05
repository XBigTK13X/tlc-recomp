extends Rr1Screen

signal answered(accepted: bool)

const OK_SPOT = "ok"
const CANCEL_SPOT = "cancel"

var message_key = ""
var has_cancel = false
var box: TlcActor = null
var message: TlcActor = null
var _answered = false

func enter() -> void:
	var box_key = Rr1Assets.DIALOG_BOX_CANCEL_OK if has_cancel else Rr1Assets.DIALOG_BOX_OK
	box = create_placed_actor(box_key, Rr1Assets.DIALOG_BOX_LAYER, Rr1Assets.DIALOG_BOX_POSITION)
	box.show_still(Rr1Assets.SheetTrack.FIRST)
	message = create_placed_actor(message_key, Rr1Assets.DIALOG_MESSAGE_LAYER, Rr1Assets.DIALOG_MESSAGE_POSITION)
	message.show_still(Rr1Assets.SheetTrack.FIRST)
	if has_cancel:
		hotspots.add_rect(CANCEL_SPOT, Rr1Assets.DIALOG_CANCEL_HOTSPOT)
	hotspots.add_rect(OK_SPOT, Rr1Assets.DIALOG_OK_HOTSPOT)

func on_hotspot(spot_name: String) -> void:
	answer(spot_name == OK_SPOT)

func answer(accepted: bool) -> void:
	if _answered:
		return
	_answered = true
	hotspots.input_locked = true
	answered.emit(accepted)
	module.close_overlay()
