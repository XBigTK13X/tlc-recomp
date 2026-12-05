extends Rr1Screen

const BUTTON_LAYER = 160
const YES_SPOT = "yes"
const NO_SPOT = "no"

var box: TlcActor = null
var question: TlcActor = null
var yes_button: TlcActor = null
var no_button: TlcActor = null
var _answered = false

func enter() -> void:
	stop_sound()
	box = create_placed_actor(Rr1Assets.QUIT_DIALOG_BOX, Rr1Assets.DIALOG_BOX_LAYER, Rr1Assets.DIALOG_BOX_POSITION)
	box.show_still(Rr1Assets.SheetTrack.FIRST)
	question = create_placed_actor(Rr1Assets.QUIT_DIALOG_MESSAGE, Rr1Assets.DIALOG_MESSAGE_LAYER, Rr1Assets.DIALOG_MESSAGE_POSITION)
	question.show_still(Rr1Assets.SheetTrack.FIRST)
	yes_button = create_placed_actor(Rr1Assets.QUIT_YES_BUTTON, BUTTON_LAYER, Rr1Assets.QUIT_YES_BUTTON_POSITION)
	yes_button.resume()
	no_button = create_placed_actor(Rr1Assets.QUIT_NO_BUTTON, BUTTON_LAYER, Rr1Assets.QUIT_NO_BUTTON_POSITION)
	no_button.resume()
	hotspots.add_rect(YES_SPOT, Rr1Assets.QUIT_YES_HOTSPOT)
	hotspots.add_rect(NO_SPOT, Rr1Assets.QUIT_NO_HOTSPOT)
	start_line(Rr1Assets.QUIT_QUESTION)

func on_hotspot(spot_name: String) -> void:
	if _answered:
		return
	_answered = true
	hotspots.input_locked = true
	stop_sound()
	if spot_name == YES_SPOT:
		_say_goodbye()
	else:
		module.close_overlay()

func _say_goodbye() -> void:
	if not await say_line(Rr1Assets.QUIT_GOODBYE):
		return
	module.leave_game()
