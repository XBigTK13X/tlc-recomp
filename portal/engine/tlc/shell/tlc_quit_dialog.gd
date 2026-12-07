class_name TlcQuitDialog
extends TlcShellScreen

signal close_requested
signal leave_requested

const BUTTON_LAYER = 160
const YES_SPOT = "yes"
const NO_SPOT = "no"

var box_key = ""
var box_layer = 0
var box_position = Vector2i.ZERO
var question_key = ""
var question_layer = 0
var question_position = Vector2i.ZERO
var yes_button_key = ""
var yes_button_position = Vector2i.ZERO
var no_button_key = ""
var no_button_position = Vector2i.ZERO
var yes_hotspot = Rect2i()
var no_hotspot = Rect2i()
var question_line = ""
var goodbye_line = ""
var box: TlcActor = null
var question: TlcActor = null
var yes_button: TlcActor = null
var no_button: TlcActor = null
var _answered = false

func enter() -> void:
	stop_sound()
	box = create_still_actor(box_key, box_layer, box_position)
	question = create_still_actor(question_key, question_layer, question_position)
	yes_button = create_placed_actor(yes_button_key, BUTTON_LAYER, yes_button_position)
	yes_button.resume()
	no_button = create_placed_actor(no_button_key, BUTTON_LAYER, no_button_position)
	no_button.resume()
	hotspots.add_rect(YES_SPOT, yes_hotspot)
	hotspots.add_rect(NO_SPOT, no_hotspot)
	start_line(question_line)

func on_hotspot(spot_name: String) -> void:
	if _answered:
		return
	_answered = true
	hotspots.input_locked = true
	stop_sound()
	if spot_name == YES_SPOT:
		_say_goodbye()
	else:
		_decline()

func _decline() -> void:
	close_requested.emit()

func _say_goodbye() -> void:
	if not await say_line(goodbye_line):
		return
	leave_requested.emit()
