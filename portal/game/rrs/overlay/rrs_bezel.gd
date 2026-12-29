class_name RrsBezel
extends RrsScreen

enum State { SLIDING_IN, OPEN, SLIDING_OUT, DONE }

const GROUP_POINTS = "total_points"
const GROUP_RANK = "rank"
const GROUP_QUIT = "quit"
const GROUP_OPTIONS = "options"
const GROUP_ACTIVITIES = "activities_finished"
const GROUP_STAGES = "stages_reached"
const PICTURE_EVENT = 1

var table: Dictionary = {}
var rules: RrsBezelRules = null
var state = State.SLIDING_IN
var view: RrsComposition = null
var plate: RrsScorePlate = null
var upper_offset = RrsAssets.BEZEL_SLIDE_ABOVE
var lower_offset = RrsAssets.BEZEL_SLIDE_BELOW
var line_key = ""
var then_screen = ""
var rewarded = 0
var stage_reached = 0
var _rest_positions: Dictionary = {}
var _hidden_plate: RrsScorePlate = null
var _timer: TlcStepTimer = null

func enter() -> void:
	freezes_screens_below = true
	table = words().table(RrsAssets.TABLE_BEZEL)
	rules = RrsBezelRules.create(table, session().random)
	var record = session().record()
	rewarded = int(record.get("rewarded", 0))
	stage_reached = int(record.get("stage", 0))
	var below = flow.base_screen() as RrsScreen
	if below != null:
		below.show_pad(false)
	if below != null and below.score_plate != null:
		_hidden_plate = below.score_plate
		_hidden_plate.set_visible(false)
	silence_sounds()
	_build(int(record.get("total_points", 0)), int(record.get("rank", 0)))
	_timer = TlcStepTimer.create(RrsAssets.BEZEL_SLIDE_MILLISECONDS)
	_place()

func exit() -> void:
	stop_line()
	var below = flow.base_screen() as RrsScreen
	if below != null:
		below.show_pad(true)
	if _hidden_plate != null:
		_hidden_plate.set_visible(true)

func row_actor(row_index: int) -> TlcActor:
	if row_index == RrsAssets.BEZEL_TOTAL_POINTS_ROW:
		return plate.actor
	return view.row_actor(row_index)

func group_rows(group: String) -> Array:
	var rows: Array = []
	for row_index in table.control_rows[group]:
		rows.append(int(row_index))
	return rows

func on_advance(milliseconds: int) -> void:
	if state != State.SLIDING_IN and state != State.SLIDING_OUT:
		return
	if not _timer.advance(milliseconds):
		return
	var sliding_in = state == State.SLIDING_IN
	var upper_target = 0 if sliding_in else RrsAssets.BEZEL_SLIDE_ABOVE
	var lower_target = 0 if sliding_in else RrsAssets.BEZEL_SLIDE_BELOW
	upper_offset = RrsBezelRules.slide_position(upper_offset, upper_target, RrsAssets.BEZEL_SLIDE_PIXELS)
	lower_offset = RrsBezelRules.slide_position(lower_offset, lower_target, RrsAssets.BEZEL_SLIDE_PIXELS)
	_place()
	if upper_offset != upper_target or lower_offset != lower_target:
		return
	if sliding_in:
		state = State.OPEN
	else:
		state = State.DONE
		module.replace_overlay(then_screen)

func zone_at(point: Vector2i) -> String:
	var row_index = row_at(point)
	if row_index < 0:
		return super(point) if module.bezel_button.covers(point) else ANYWHERE_ZONE
	var acts = row_index in [RrsAssets.BEZEL_QUIT_ROW, RrsAssets.BEZEL_OPTIONS_ROW, RrsAssets.BEZEL_TOTAL_POINTS_ROW]
	return "row_%d" % row_index if acts or group_rows(GROUP_ACTIVITIES).has(row_index) or group_rows(GROUP_STAGES).has(row_index) else ""

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		click(Vector2i(button.position))
	return true

func click(point: Vector2i) -> void:
	if module.bezel_button.covers(point):
		slide_out()
		return
	if state != State.OPEN:
		return
	stop_line()
	var row_index = row_at(point)
	if row_index < 0:
		slide_out()
	elif row_index == RrsAssets.BEZEL_QUIT_ROW:
		slide_out(QUIT_ROUTE)
	elif row_index == RrsAssets.BEZEL_OPTIONS_ROW:
		slide_out(OPTIONS_ROUTE)
	elif row_index == RrsAssets.BEZEL_TOTAL_POINTS_ROW:
		say(str(table.points.sound))
	elif group_rows(GROUP_ACTIVITIES).has(row_index):
		say(rules.next_line(RrsBezelRules.ACTIVITIES, rewarded))
	elif group_rows(GROUP_STAGES).has(row_index):
		say(rules.next_line(RrsBezelRules.STAGES, stage_reached))

func row_at(point: Vector2i) -> int:
	for row_index in range(view.rows.size() - 1, RrsAssets.BEZEL_ACTIVITY_POINTS_ROW, -1):
		var actor = row_actor(row_index)
		if actor != null and actor.is_opaque_at(point):
			return row_index
	return -1

func can_toggle_options() -> bool:
	return state == State.OPEN

func on_key_event(event: InputEventKey) -> bool:
	if event.echo or state != State.OPEN:
		return true
	stop_line()
	if event.keycode == KEY_ESCAPE:
		slide_out(QUIT_ROUTE)
	elif event.keycode == KEY_P and event.ctrl_pressed:
		slide_out(OPTIONS_ROUTE)
	elif event.keycode == KEY_TAB:
		slide_out()
	elif event.keycode == KEY_M and event.ctrl_pressed:
		module.toggle_music()
	return true

func handle_back() -> void:
	if state == State.OPEN:
		slide_out(QUIT_ROUTE)

func slide_out(next_screen: String = "") -> void:
	if state != State.SLIDING_IN and state != State.OPEN:
		return
	stop_line()
	then_screen = next_screen
	state = State.SLIDING_OUT
	_timer.restart()

func say(sound_key: String) -> void:
	line_key = sound_key
	play_sound(sound_key, TlcSoundChannel.Category.SPEECH)

func stop_line() -> void:
	if line_key != "":
		stop_sound_key(line_key)
	line_key = ""

func _build(total_points: int, rank: int) -> void:
	view = composition(RrsAssets.BEZEL_COMPOSITION)
	view.build(self)
	release_actor(view.row_actor(RrsAssets.BEZEL_TOTAL_POINTS_ROW))
	view.row_actor(RrsAssets.BEZEL_ACTIVITY_POINTS_ROW).visible = false
	for row_index in view.rows.size():
		if row_index == RrsAssets.BEZEL_TOTAL_POINTS_ROW:
			continue
		var actor = view.row_actor(row_index)
		actor.layer = layer_base + RrsAssets.BEZEL_ROW_LAYER + row_index
		_rest_positions[row_index] = actor.base_position
	_show(RrsAssets.BEZEL_RANK_ROW, rank + RrsAssets.BEZEL_FIRST_RANK_EVENT)
	_show(RrsAssets.BEZEL_QUIT_ROW, PICTURE_EVENT)
	_show(RrsAssets.BEZEL_OPTIONS_ROW, PICTURE_EVENT)
	for counted in [[GROUP_ACTIVITIES, rewarded], [GROUP_STAGES, stage_reached]]:
		var rows = group_rows(counted[0])
		for ii in rows.size():
			_show(rows[ii], mini(ii, counted[1]) + PICTURE_EVENT)
	plate = RrsScorePlate.create(self, RrsScorePlate.Kind.TOTAL, total_points, RrsAssets.BEZEL_ROW_LAYER + RrsAssets.BEZEL_TOTAL_POINTS_ROW)

func _show(row_index: int, event_index: int) -> void:
	view.row_actor(row_index).show_event(event_index)

func _place() -> void:
	for row_index in _rest_positions:
		var offset = lower_offset
		if row_index == RrsAssets.BEZEL_RANK_ROW:
			offset = -upper_offset
		view.row_actor(row_index).move_to(_rest_positions[row_index] + Vector2i(0, offset))
	plate.set_offset(Vector2i(0, -upper_offset))
