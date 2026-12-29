class_name RrsEntranceScreen
extends RrsRoomScreen

const ENTRANCE_STEP_MILLISECONDS = 125
const IDLE_MILLISECONDS = 60000
const MOUTH_OFFSET = 1
const REST_EVENT = 1

var line_queue: RrsLineQueue = null
var opening_lines: Array = []
var reminders: Array = []
var opening_is_past = false
var idle_milliseconds = 0
var wanted_cue = ""
var _way_in_region = 0
var _destination = ""
var _last_reminder = -1

func open_entrance(composition_key: String, way_in_region: int, destination: String) -> void:
	open_room(composition_key, "", ENTRANCE_STEP_MILLISECONDS)
	_way_in_region = way_in_region
	_destination = destination
	line_queue = RrsLineQueue.create(self, _take_cue, _is_cue_busy, _talker)
	line_queue.ended.connect(_on_list_ended)

func exit() -> void:
	line_queue.stop()
	super()

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.echo or is_locked:
		return true
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		lead_in()
	elif event.keycode == KEY_F1:
		idle_milliseconds = 0
		line_queue.start_after_clip(_next_lines())
	elif shell_key(event) and event.keycode != KEY_M:
		_drop_line()
	return true

func zone_at(point: Vector2i) -> String:
	if region_has(_way_in_region, point):
		return "way_in"
	var figure = figure_zone_at(point)
	return figure if figure != "" else super(point)

func figure_zone_at(_point: Vector2i) -> String:
	return ""

func click(point: Vector2i) -> void:
	if is_locked:
		return
	if region_has(_way_in_region, point):
		lead_in()
	else:
		_click_figures(point)

func lead_in() -> void:
	is_locked = true
	has_left = true
	module.travel(_destination)

func call_sam() -> void:
	opening_is_past = true
	_call_speaker(RrsLineQueue.CUE_SAM)

func call_host(cue: String) -> void:
	if opening_is_past or not line_queue.is_running():
		_call_speaker(cue)

func next_reminder() -> Array:
	for ii in reminders.size():
		_last_reminder = (_last_reminder + 1) % reminders.size()
		if wanted_cue == "" or reminders[_last_reminder][0].get("cue", "") == wanted_cue:
			break
	wanted_cue = ""
	return reminders[_last_reminder]

func _call_speaker(cue: String) -> void:
	if opening_is_past:
		wanted_cue = cue
	idle_milliseconds = 0
	line_queue.start(_next_lines())

func _next_lines() -> Array:
	if opening_is_past:
		return next_reminder()
	opening_is_past = true
	return opening_lines

func _update(milliseconds: int) -> void:
	_update_figures()
	line_queue.advance(milliseconds)
	if line_queue.is_running() or not has_stepped or not is_top_screen():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds >= IDLE_MILLISECONDS:
		idle_milliseconds = 0
		line_queue.start(next_reminder())

func _step() -> void:
	if not has_stepped:
		_start_opening()
	_step_figures()

func _drop_line() -> void:
	idle_milliseconds = 0
	line_queue.stop()

func _on_list_ended() -> void:
	idle_milliseconds = 0

func _take_cue(cue: String) -> void:
	if cue == RrsLineQueue.CUE_SAM:
		opening_is_past = true
	elif cue == RrsLineQueue.CUE_PROP:
		_play_prop()
	else:
		_host_takes_word(cue)

func _is_cue_busy() -> bool:
	return false

func _talker(speaker: String) -> Dictionary:
	return {"actor": _mouth_of(speaker), "offset": MOUTH_OFFSET, "rest": REST_EVENT, "is_hidden": false}

func _start_opening() -> void:
	line_queue.start(opening_lines)

func _mouth_of(_speaker: String) -> TlcActor:
	return null

func _click_figures(_point: Vector2i) -> void:
	pass

func _host_takes_word(_cue: String) -> void:
	pass

func _play_prop() -> void:
	pass

func _update_figures() -> void:
	pass

func _step_figures() -> void:
	pass
