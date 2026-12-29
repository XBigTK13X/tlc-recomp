class_name RrsMirrorHallScreen
extends RrsScreen

const STEP_MILLISECONDS = 83
const SAM_CORNER = Vector2i(240, 300)

var finished = false
var has_round = false
var hall_composition: RrsComposition = null
var sam: RrsSam = null
var visitor: RrsWorldVisitor = null
var talker: RrsMirrorHallTalker = null
var opening = RrsMirrorHallRules.Opening.SILENT
var step_timer: TlcStepTimer = null
var has_stepped = false
var has_left = false
var level = 0

func enter() -> void:
	var record = session().record()
	finished = int(record.finished) == RrsProgress.FINISHED
	has_round = session().unfinished.has(RrsProgress.ENTRY_MIRROR)
	level = int(record.mirror)
	opening = RrsMirrorHallRules.opening(finished, has_round)
	var key = RrsAssets.MIRROR_HALL_FINISHED_COMPOSITION if RrsMirrorHallRules.door_is_open(finished) else RrsAssets.MIRROR_HALL_COMPOSITION
	hall_composition = composition(key)
	hall_composition.build(self)
	visitor = RrsWorldVisitor.create(self, hall_composition)
	if RrsMirrorHallRules.visitor_waits(finished, has_round):
		visitor.stand_waiting()
	sam = RrsSam.create(self)
	sam.stand_at(SAM_CORNER, true)
	talker = RrsMirrorHallTalker.create(self, sam, visitor)
	step_timer = TlcStepTimer.create(STEP_MILLISECONDS)

func exit() -> void:
	has_left = true
	talker.stop()
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	talker.update(milliseconds)
	if step_timer.advance(milliseconds):
		_step()
	if has_stepped and is_top_screen():
		talker.count_idle(milliseconds)

func allows_bezel() -> bool:
	return not has_left and session().has_active()

func allows_options() -> bool:
	return allows_bezel()

func allows_quit_question() -> bool:
	return not has_left

func zone_at(point: Vector2i) -> String:
	if _is_on_visitor(point):
		return "visitor"
	if sam.bounds().has_point(point):
		return "sam"
	return "door" if _is_on_door(point) else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if has_left or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return true
	if shell_pointer(event):
		_drop_line()
		return true
	click(Vector2i(button.position))
	return true

func click(point: Vector2i) -> void:
	if has_left:
		return
	_interrupt()
	if _is_on_visitor(point):
		if RrsMirrorHallRules.board_is_open(finished, has_round):
			_open_board()
		else:
			talker.say_plain_line()
	elif sam.bounds().has_point(point):
		talker.say_sam_line()
	elif _is_on_door(point):
		if RrsMirrorHallRules.door_is_open(finished):
			_leave_by_door()
		else:
			talker.say_door_line()

func on_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.echo or has_left:
		return true
	if event.keycode == KEY_TAB:
		_drop_line()
		shell_key(event)
		return true
	_interrupt()
	if shell_key(event):
		return true
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		if RrsMirrorHallRules.enter_leaves(finished):
			_leave_by_door()
		else:
			_open_board()
	return true

func handle_back() -> void:
	if has_left:
		return
	_interrupt()
	open_quit_question()

func _step() -> void:
	if not has_stepped:
		has_stepped = true
		_start_opening()
	talker.step()
	talker.start_music_if_quiet()

func _start_opening() -> void:
	var first = opening
	opening = RrsMirrorHallRules.Opening.SILENT
	if first == RrsMirrorHallRules.Opening.INTRODUCTION:
		talker.say_introduction(level)
	elif first == RrsMirrorHallRules.Opening.PRAISE:
		talker.say_praise()

func _drop_line() -> void:
	opening = RrsMirrorHallRules.Opening.SILENT
	talker.interrupt()

func _interrupt() -> void:
	_drop_line()
	if RrsMirrorHallRules.dismisses_visitor(finished, has_round):
		talker.dismiss_visitor()

func _is_on_visitor(point: Vector2i) -> bool:
	if _includes(hall_composition.region(RrsAssets.MIRROR_HALL_VISITOR_PLACE), point):
		return true
	return [visitor.arrival, visitor.departure, visitor.waiting].any(func(actor): return actor.is_opaque_at(point))

func _is_on_door(point: Vector2i) -> bool:
	var number = RrsAssets.MIRROR_HALL_OPEN_DOOR if RrsMirrorHallRules.door_is_open(finished) else RrsAssets.MIRROR_HALL_CLOSED_DOOR
	return _includes(hall_composition.region(number), point)

func _includes(edges: Rect2i, point: Vector2i) -> bool:
	return Rect2i(edges.position, edges.size + Vector2i.ONE).has_point(point)

func _open_board() -> void:
	has_left = true
	talker.stop()
	session().unfinished.erase(RrsProgress.ENTRY_MIRROR)
	module.replace_screen(RrsModule.MIRROR_SCREEN)

func _leave_by_door() -> void:
	has_left = true
	talker.stop()
	session().advance()
	module.travel(RrsModule.PROGRESS_SCREEN)
