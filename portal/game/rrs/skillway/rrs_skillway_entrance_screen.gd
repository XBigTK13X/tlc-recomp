class_name RrsSkillwayEntranceScreen
extends RrsEntranceScreen

const HOST_CUES = ["first_host", "second_host"]
const BLINK_EVENT = 2
const REST_STEPS = 20
const TAIL_FIRST_EVENT = 2
const TAIL_LAST_EVENT = 13

var sam_gesture: TlcActor = null
var sam_head: TlcActor = null
var sam_tail: TlcActor = null
var host_heads: Array = []
var host_bodies: Array = []
var front_host = 0
var is_changing = false
var _rest_steps = {}

func enter() -> void:
	var table: Dictionary = words().table(RrsAssets.TABLE_SKILLWAY_ENTRANCE)
	var record = session().record()
	var room = int(table.room_order[int(record.skillway)])
	var rule: Dictionary = table.rooms[room].rules[int(record.skillway_sets[room])]
	opening_lines = rule.introduction
	reminders = rule.reminders
	wanted_cue = HOST_CUES[0]
	open_entrance(str(table.composition), RrsAssets.ENTRANCE_SKILLWAY_WAY_IN_REGION, RrsModule.SKILLWAY_SCREEN)
	sam_gesture = sheet_actor(RrsAssets.ENTRANCE_SKILLWAY_SAM_GESTURE_SHEET)
	sam_head = sheet_actor(RrsAssets.ENTRANCE_SKILLWAY_SAM_HEAD_SHEET)
	sam_tail = sheet_actor(RrsAssets.ENTRANCE_SKILLWAY_SAM_TAIL_SHEET)
	host_heads = RrsAssets.ENTRANCE_SKILLWAY_HOST_HEAD_SHEETS.map(sheet_actor)
	host_bodies = RrsAssets.ENTRANCE_SKILLWAY_HOST_BODY_SHEETS.map(sheet_actor)
	sam_gesture.play(FIRST_TRACK)
	sam_tail.show_event(TAIL_FIRST_EVENT)
	_stand(sam_head)
	_show_front_host()

func _is_cue_busy() -> bool:
	return is_changing

func _mouth_of(speaker: String) -> TlcActor:
	return sam_head if speaker == RrsLineQueue.CUE_SAM else host_heads[front_host]

func figure_zone_at(point: Vector2i) -> String:
	if host_heads[front_host].is_opaque_at(point) or host_bodies[front_host].is_opaque_at(point):
		return "host"
	return "sam" if [sam_gesture, sam_head, sam_tail].any(func(actor): return actor.is_opaque_at(point)) else ""

func _click_figures(point: Vector2i) -> void:
	if host_heads[front_host].is_opaque_at(point):
		call_host(HOST_CUES[front_host])
	elif host_bodies[front_host].is_opaque_at(point):
		call_host(HOST_CUES[1 - front_host])
	elif [sam_gesture, sam_head, sam_tail].any(func(actor): return actor.is_opaque_at(point)):
		call_sam()

func _play_prop() -> void:
	if sam_gesture.state == TlcActor.ActorState.HELD:
		sam_gesture.resume()

func _host_takes_word(cue: String) -> void:
	if cue == HOST_CUES[front_host]:
		return
	is_changing = true
	line_queue.forget_actor(host_heads[front_host])
	host_heads[front_host].hide_actor()
	host_bodies[front_host].resume()
	play_sound(RrsAssets.ENTRANCE_SKILLWAY_HOSTS_SWAP_SOUND)

func _update_figures() -> void:
	if is_changing and host_bodies[front_host].state == TlcActor.ActorState.HELD:
		is_changing = false
		host_bodies[front_host].hide_actor()
		front_host = 1 - front_host
		_show_front_host()

func _step_figures() -> void:
	var tail_event = sam_tail.event_index + 1
	sam_tail.show_event(tail_event if tail_event <= TAIL_LAST_EVENT else TAIL_FIRST_EVENT)
	_blink(sam_head)
	if not is_changing:
		_blink(host_heads[front_host])

func _show_front_host() -> void:
	host_bodies[front_host].play(FIRST_TRACK)
	_stand(host_heads[front_host])

func _stand(head: TlcActor) -> void:
	_rest_steps[head] = REST_STEPS
	head.show_event(REST_EVENT)

func _blink(head: TlcActor) -> void:
	if line_queue.is_talking(head):
		_rest_steps[head] = REST_STEPS
		return
	_rest_steps[head] -= 1
	if _rest_steps[head] > 0:
		return
	if head.event_index == REST_EVENT:
		head.show_event(BLINK_EVENT)
		_rest_steps[head] = 1
	else:
		_stand(head)
