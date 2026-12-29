class_name RrsWorldScreen
extends RrsScreen

enum State { ARRIVING, FIRST_VISIT, VISITOR_ARRIVAL, WAITING }

const STEP_MILLISECONDS = 83
const IDLE_MILLISECONDS = 30000
const NEXT_VIEW_LEFT = 620
const PREVIOUS_VIEW_RIGHT = 20
const FRONT_LAYER = 105
const REGION_LIMIT = 5
const LATER_DOOR_STAGE = 4
const EVENT_CALLBACK = -500
const CALLBACK_START_SEQUENCE = 1
const SEQUENCE_KIND = "sequence"
const REGION_KINDS = ["region", "sequence_region"]
const SAM_TURNS = "world_sam"
const VISITOR_TURNS = "world_visitor"

var table: Dictionary = {}
var state = State.ARRIVING
var view = 0
var view_composition: RrsComposition = null
var sam: RrsSam = null
var visitor: RrsWorldVisitor = null
var line_queue: RrsLineQueue = null
var step_timer: TlcStepTimer = null
var shows_pad = false
var is_walking = false
var has_entered = false
var has_left = false
var idle_milliseconds = 0
var music_started = false
var knocked_doors: Dictionary = {}
var spaced_row = -1
var _opening_sound_played = false
var _music: TlcMusicPlayer = null

func enter() -> void:
	table = words().table(RrsAssets.TABLE_WORLD)
	stage.draws_cels_past_edges = true
	line_queue = RrsLineQueue.create(self, _take_cue, _is_cue_busy, _talker)
	line_queue.ended.connect(_restart_idle)
	step_timer = TlcStepTimer.create(STEP_MILLISECONDS)
	_music = module.host.use_music_player()
	_music.stop()
	_music.seamless_loops = true
	view = int(session().record().get("world_view", 0))
	_build_view(true)
	sam = RrsSam.create(self)
	sam.drop_in()
	shows_pad = shows_pad or DisplayServer.is_touchscreen_available()
	RrsWorldPad.add_to(self, shows_pad)
	held_controls.pressed.connect(_on_control_pressed)

func exit() -> void:
	has_left = true
	line_queue.stop()
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)
	_music.stop()
	stage.draws_cels_past_edges = false

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	if visitor != null:
		visitor.update()
	line_queue.advance(milliseconds)
	if step_timer.advance(milliseconds):
		_step()
	_count_idle(milliseconds)

func allows_bezel() -> bool:
	return not has_left and session().has_active()

func allows_options() -> bool:
	return not has_left and session().has_active()

func allows_quit_question() -> bool:
	return not has_left

func zone_at(point: Vector2i) -> String:
	var row_index = _sequence_row_at(point)
	if row_index >= 0:
		return "row_%d" % row_index
	if sam.bounds().has_point(point):
		return "sam"
	var number = _region_at(point)
	return "region_%d" % number if number > 0 else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if shell_pointer(event):
		_interrupt()
		return true
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		click(Vector2i(button.position))
	return true

func click(point: Vector2i) -> void:
	if has_left or state == State.ARRIVING:
		return
	_interrupt()
	var row_index = _sequence_row_at(point)
	if row_index >= 0:
		_click_sequence(row_index)
	elif sam.bounds().has_point(point):
		say_sam_line()
	else:
		var number = _region_at(point)
		if number > 0:
			_click_region(number)

func on_key_event(event: InputEventKey) -> bool:
	if event.echo or has_left:
		return true
	_interrupt()
	if shell_key(event):
		return true
	match event.keycode:
		KEY_SPACE:
			_play_next_sequence()
		KEY_F1:
			say_sam_line()
	return true

func handle_back() -> void:
	if has_left:
		return
	_interrupt()
	open_quit_question()

func say_sam_line() -> void:
	var lines: Array = table[RrsAssets.WORLD_FIELD_SAM_LINES]
	if state != State.ARRIVING:
		state = State.WAITING
	line_queue.start(lines[session().next_turn(SAM_TURNS, lines.size())])

func say_visitor_line() -> void:
	if state == State.FIRST_VISIT:
		_let_visitor_arrive()
		return
	var lines: Array = table[RrsAssets.WORLD_FIELD_VISITOR_LINES]
	state = State.WAITING
	line_queue.start(lines[session().next_turn(VISITOR_TURNS, lines.size())])

func _step() -> void:
	if not _opening_sound_played:
		_opening_sound_played = true
		play_sound(RrsAssets.WORLD_OPENING_SOUND)
	if state != State.ARRIVING and is_top_screen():
		_move_sam()
	sam.crouch_held = is_top_screen() and held_controls.is_held(RrsWorldPad.DOWN)
	sam.talking = line_queue.is_talking(sam.head)
	sam.step()
	if visitor != null:
		visitor.talking = line_queue.is_talking(visitor.waiting)
		visitor.step()
	_change_view_if_due()
	_advance_state()

func _move_sam() -> void:
	var left = held_controls.is_held(RrsWorldPad.LEFT)
	var right = held_controls.is_held(RrsWorldPad.RIGHT)
	var up = held_controls.is_held(RrsWorldPad.UP)
	var down = held_controls.is_held(RrsWorldPad.DOWN)
	if left or right or up or down:
		_restart_idle()
	if is_walking:
		if left == right or left != sam.facing_left:
			_stop_walking()
			return
		if up and sam.motion == RrsSam.Motion.WALK:
			_stop_walking()
			sam.leap()
			return
	if not sam.is_ready():
		return
	if up and not down:
		if left == right:
			sam.jump()
		else:
			sam.face(left)
			sam.leap()
	elif down and not up:
		sam.crouch()
	elif left != right:
		sam.face(left)
		is_walking = true
		sam.walk()

func _stop_walking() -> void:
	is_walking = false
	sam.finish()

func _change_view_if_due() -> void:
	var shown = sam.bounds()
	if not has_entered:
		has_entered = shown.position.x > 0 and shown.end.x < stage.native_size.x
		return
	if not sam.facing_left and shown.position.x > NEXT_VIEW_LEFT:
		_walk_to_view(1)
	elif sam.facing_left and shown.end.x < PREVIOUS_VIEW_RIGHT:
		_walk_to_view(-1)

func _walk_to_view(direction: int) -> void:
	if visitor != null:
		line_queue.forget_actor(visitor.waiting)
		visitor = null
	view_composition.release(self)
	view = posmod(view + direction, RrsAssets.WORLD_COMPOSITIONS.size())
	_build_view(false)
	sam.move_by(-direction * stage.native_size.x)
	if session().has_active():
		session().record().world_view = view

func _build_view(sets_palette: bool) -> void:
	knocked_doors = {}
	spaced_row = -1
	view_composition = composition(RrsAssets.WORLD_COMPOSITIONS[view])
	view_composition.build(self, 0, sets_palette)
	for row_index in view_composition.rows.size():
		var actor = view_composition.row_actor(row_index)
		if actor == null:
			continue
		if int(view_composition.rows[row_index].lookup_number) >= RrsAssets.WORLD_FRONT_NUMBER:
			actor.layer = FRONT_LAYER
		actor.screen_callback.connect(_on_sequence_callback)
		actor.play(FIRST_TRACK)
	visitor = RrsWorldVisitor.create(self, view_composition)

func _on_sequence_callback(code: int, event: TlcAnimationEvent) -> void:
	if code != EVENT_CALLBACK or event.offset_x != CALLBACK_START_SEQUENCE or _is_visitor_number(event.offset_y):
		return
	var second = view_composition.actor(event.offset_y)
	if second != null:
		second.resume()

func _advance_state() -> void:
	match state:
		State.ARRIVING:
			if sam.is_ready():
				_open_world()
		State.FIRST_VISIT:
			if not line_queue.is_running():
				_let_visitor_arrive()
		State.VISITOR_ARRIVAL:
			if not line_queue.is_running():
				state = State.WAITING
	if state == State.WAITING and not music_started and not line_queue.is_running():
		_start_music()

func _open_world() -> void:
	var is_new_player = int(session().record().get("activity", 0)) == RrsProgress.NEW_PLAYER_ACTIVITY
	session().world_opened()
	_restart_idle()
	if is_new_player:
		state = State.FIRST_VISIT
		line_queue.start(table[RrsAssets.WORLD_FIELD_FIRST_VISIT])
	else:
		state = State.WAITING

func _let_visitor_arrive() -> void:
	state = State.VISITOR_ARRIVAL
	line_queue.start(table[RrsAssets.WORLD_FIELD_VISITOR_ARRIVES])

func _start_music() -> void:
	music_started = true
	_music.play(str(table[RrsAssets.WORLD_FIELD_MUSIC]), true)
	module.apply_music()

func _count_idle(milliseconds: int) -> void:
	if state != State.WAITING or line_queue.is_running() or not is_top_screen():
		return
	idle_milliseconds += milliseconds
	if idle_milliseconds >= IDLE_MILLISECONDS:
		_restart_idle()
		say_sam_line()

func _restart_idle() -> void:
	idle_milliseconds = 0

func _interrupt() -> void:
	line_queue.stop()
	_restart_idle()

func _on_control_pressed(_control_name: String) -> void:
	if not has_left:
		_interrupt()

func _take_cue(cue: String) -> void:
	if visitor == null:
		return
	if cue == RrsLineQueue.CUE_VISITOR:
		visitor.arrive()
	elif cue == RrsLineQueue.CUE_VISITOR_LEAVES:
		visitor.leave()

func _is_cue_busy() -> bool:
	return visitor != null and visitor.is_moving()

func _talker(speaker: String) -> Dictionary:
	if speaker == RrsLineQueue.CUE_SAM:
		return {"actor": sam.head, "offset": RrsSam.MOUTH_OFFSET, "rest": RrsSam.HEAD_REST_EVENT, "is_hidden": not sam.is_ready()}
	if visitor == null:
		return {}
	return {"actor": visitor.waiting, "offset": RrsWorldVisitor.MOUTH_OFFSET, "rest": RrsWorldVisitor.REST_EVENT, "is_hidden": visitor.state != RrsWorldVisitor.State.WAITING}

func _sequence_row_at(point: Vector2i) -> int:
	var found = -1
	var found_is_front = false
	for row_index in view_composition.rows.size():
		var actor = view_composition.row_actor(row_index)
		var number = int(view_composition.rows[row_index].lookup_number)
		if actor == null or RrsAssets.WORLD_UNCLICKABLE_NUMBERS.has(number) or not actor.is_opaque_at(point):
			continue
		var is_front = number >= RrsAssets.WORLD_FRONT_NUMBER
		if is_front or not found_is_front:
			found = row_index
			found_is_front = is_front
	return found

func _click_sequence(row_index: int) -> void:
	if _is_visitor_number(int(view_composition.rows[row_index].lookup_number)):
		say_visitor_line()
	else:
		view_composition.row_actor(row_index).resume()

func _is_visitor_number(number: int) -> bool:
	return number >= RrsAssets.WORLD_VISITOR_NUMBERS.x and number <= RrsAssets.WORLD_VISITOR_NUMBERS.y

func _region_at(point: Vector2i) -> int:
	var seen = 0
	for row_index in view_composition.rows.size():
		if not REGION_KINDS.has(view_composition.rows[row_index].kind):
			continue
		var edges = view_composition.row_rect(row_index)
		if Rect2i(edges.position, edges.size + Vector2i.ONE).has_point(point):
			return absi(int(view_composition.rows[row_index].lookup_number))
		seen += 1
		if seen >= REGION_LIMIT:
			break
	return 0

func _click_region(number: int) -> void:
	if number == RrsAssets.WORLD_DECORATION_REGION:
		view_composition.actor(number).resume()
	elif session().take_door(number):
		has_left = true
		line_queue.stop()
		module.open_stop()
	else:
		_react_to_closed_door(number)

func _react_to_closed_door(number: int) -> void:
	var door = RrsProgress.find_door(words().doors(), number)
	if door.is_empty():
		return
	var reaction: Dictionary = door.closed
	if reaction.has("later"):
		var is_later = int(session().record().get("stage", 0)) >= LATER_DOOR_STAGE
		if reaction.has("sequence"):
			is_later = knocked_doors.has(number)
		if is_later:
			reaction = reaction.later
	knocked_doors[number] = true
	if reaction.has("sequence"):
		view_composition.actor(int(str(reaction.sequence).get_slice(":", 1))).resume()
	else:
		play_sound(str(reaction.sound))

func _play_next_sequence() -> void:
	var not_spaced: Array = table[RrsAssets.WORLD_FIELD_NOT_SPACED]
	var row_count = view_composition.rows.size()
	for offset in range(1, row_count + 1):
		var row_index = posmod(spaced_row + offset, row_count)
		var row: Dictionary = view_composition.rows[row_index]
		var number = int(row.lookup_number)
		if row.kind != SEQUENCE_KIND or number >= RrsAssets.WORLD_FRONT_NUMBER or _is_visitor_number(number) or not_spaced.has(row.key):
			continue
		spaced_row = row_index
		view_composition.row_actor(row_index).resume()
		return
