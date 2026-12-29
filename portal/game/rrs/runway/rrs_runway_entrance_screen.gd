class_name RrsRunwayEntranceScreen
extends RrsEntranceScreen

const CUE_HOST = "host"
const LAST_POSE = 2

var greeting: Array = []
var is_greeting = false
var sam: TlcActor = null
var host_body: TlcActor = null
var host_mouth: TlcActor = null
var shapes: Array = []
var pose = 0
var _shape_lines: Array = []
var _shapes_wait_for_host = false

func enter() -> void:
	var table: Dictionary = words().table(RrsAssets.TABLE_RUNWAY_ENTRANCE)
	var runway = clampi(int(session().record().runway), 0, RrsProgress.LAST_RUNWAY)
	var visit = 1 if session().mark_runway_seen(runway) else 0
	var late = 1 if runway >= int(table.late_from_runway) else 0
	var place = runway % table.places.size()
	var lines: Dictionary = table.places[place]
	greeting = lines.greetings[visit]
	opening_lines = lines.instructions[late][visit]
	reminders = lines.reminders[late][visit]
	open_entrance(str(table.compositions[runway]), RrsAssets.ENTRANCE_RUNWAY_WAY_IN_REGION, RrsModule.RUNWAY_SCREEN)
	host_body = sheet_actor(RrsAssets.ENTRANCE_RUNWAY_HOST_BODY_SHEETS[place])
	host_mouth = sheet_actor(RrsAssets.ENTRANCE_RUNWAY_HOST_MOUTH_SHEETS[place])
	sam = sheet_actor(RrsAssets.ENTRANCE_RUNWAY_SAM_SHEET)
	host_body.play(FIRST_TRACK)
	for actor in [host_mouth, sam, sheet_actor(RrsAssets.ENTRANCE_RUNWAY_STILL_PART_SHEET)]:
		if actor != null:
			actor.show_event(REST_EVENT)
	for entry in table.object_lines:
		var shape = sheet_actor(str(entry.sequence))
		if shape != null:
			shape.show_event(0)
			shapes.append(shape)
			_shape_lines.append(entry.speech)

func _start_opening() -> void:
	is_greeting = true
	line_queue.start(greeting)

func _on_list_ended() -> void:
	super()
	if is_greeting:
		is_greeting = false
		opening_is_past = true
		line_queue.start(opening_lines)
	elif pose < LAST_POSE and host_body.state == TlcActor.ActorState.HELD:
		_next_pose()

func _next_lines() -> Array:
	is_greeting = false
	return super()

func _drop_line() -> void:
	is_greeting = false
	super()

func _mouth_of(speaker: String) -> TlcActor:
	return sam if speaker == RrsLineQueue.CUE_SAM else host_mouth

func figure_zone_at(point: Vector2i) -> String:
	if sam.is_opaque_at(point):
		return "sam"
	if host_body.is_opaque_at(point):
		return "host"
	var shape_index = shapes.find_custom(func(shape): return shape.is_opaque_at(point))
	return "shape_%d" % shape_index if shape_index >= 0 else ""

func _click_figures(point: Vector2i) -> void:
	if sam.is_opaque_at(point):
		_play_prop()
		call_sam()
	elif host_body.is_opaque_at(point):
		call_host(CUE_HOST)
	else:
		var shape_index = shapes.find_custom(func(shape): return shape.is_opaque_at(point))
		if shape_index >= 0:
			_drop_line()
			line_queue.start(_shape_lines[shape_index])

func _play_prop() -> void:
	if pose == 0:
		_next_pose()
		_shapes_wait_for_host = true
	else:
		_move_shapes()

func _next_pose() -> void:
	pose += 1
	host_body.resume()

func _update_figures() -> void:
	if _shapes_wait_for_host and host_body.state == TlcActor.ActorState.HELD:
		_shapes_wait_for_host = false
		_move_shapes()

func _move_shapes() -> void:
	for shape in shapes:
		shape.play(FIRST_TRACK, 0, TlcActor.NO_END_FRAME, 1)
