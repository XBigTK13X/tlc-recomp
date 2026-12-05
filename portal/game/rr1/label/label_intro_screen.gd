extends Rr1Screen

const WALKER_LAYER = 10
const DOG_LAYER = 16
const CARRY_LAYER = 15
const CURSOR_LAYER = 7
const RABBIT_LAYER = 15
const DIPPING_BRUSH_LAYER = 35
const CLIMBING_BRUSH_LAYER = 11
const MAT_HEAD_LAYER = 11
const PLAY_BUTTON_LAYER = 99
const PLAY_BUTTON_SPOT = "play_game"
const PLAY_BUTTON_HOTSPOT = Rect2i(400, 350, 81, 25)
const PAUSE_MS = 500
const DEMO_CARRY_TRACK = 2
const DEMO_REACH_TRACK = 1
const DEMO_CLIMB_TRACK = 2

var rules: LabelRules = null
var board: LabelBoard = null
var walker: TlcActor = null
var dog: TlcActor = null
var carry: TlcActor = null
var cursor: TlcActor = null
var standing: TlcActor = null
var arm: TlcActor = null
var climbing: TlcActor = null
var dipping_brush: TlcActor = null
var climbing_brush: TlcActor = null
var mat_head: TlcActor = null
var play_button: TlcActor = null
var _finished = false

func enter() -> void:
	show_scene(Rr1Assets.LABEL_PALETTE, Rr1Assets.LABEL_BACKGROUND)
	var group = module.words().group(Rr1Assets.LABEL_DEMO_GROUP)
	var records: Array = []
	for record_index in Rr1Assets.LABEL_DEMO_RECORDS:
		if record_index < group.size():
			records.append(group[record_index])
	var color = Rr1Assets.LabelPaintColor.SECOND
	board = LabelBoard.create(self)
	if records.size() == LabelRules.WORD_COUNT:
		rules = LabelRules.fixed(Rr1Session.MIN_LEVEL, records, color, Rr1Assets.LABEL_DEMO_CAN_LETTERS)
		board.deal(rules, false)
		board.show_pictures()
	walker = create_actor(Rr1Assets.LABEL_DEMO_WALKER, WALKER_LAYER)
	walker.play(Rr1Assets.SheetTrack.FIRST)
	dog = create_placed_actor(Rr1Assets.LABEL_DOG_TALKING_HEAD, DOG_LAYER, Rr1Assets.LABEL_DOG_POSITION)
	dog.reset_when_sound_idle = true
	dog.show_still(Rr1Assets.SheetTrack.FIRST)
	carry = create_actor(Rr1Assets.LABEL_RABBIT_CARRYING_CAN, CARRY_LAYER)
	carry.show_still(DEMO_CARRY_TRACK)
	cursor = create_placed_actor(Rr1Assets.LABEL_SLOT_CURSOR, CURSOR_LAYER, LabelBoard.cursor_position(Rr1Assets.LABEL_DEMO_SLOT.x, Rr1Assets.LABEL_DEMO_SLOT.y))
	standing = create_placed_actor(Rr1Assets.LABEL_RABBIT_STANDING, RABBIT_LAYER, Rr1Assets.LABEL_DEMO_RABBIT_POSITION)
	standing.select_track(DEMO_REACH_TRACK)
	standing.screen_callback.connect(_on_standing_callback)
	arm = create_actor(Rr1Assets.LABEL_RABBIT_PAINTING_ARM, RABBIT_LAYER)
	arm.screen_callback.connect(_on_arm_callback)
	climbing = create_actor(Rr1Assets.LABEL_RABBIT_CLIMBING, RABBIT_LAYER)
	climbing.select_track(DEMO_CLIMB_TRACK)
	dipping_brush = create_placed_actor(Rr1Assets.label_dipping_brush(color), DIPPING_BRUSH_LAYER, Rr1Assets.LABEL_DEMO_RABBIT_POSITION + Rr1Assets.LABEL_DIPPING_BRUSH_OFFSET)
	dipping_brush.select_track(DEMO_REACH_TRACK)
	climbing_brush = create_actor(Rr1Assets.label_climbing_brush(color), CLIMBING_BRUSH_LAYER)
	climbing_brush.select_track(DEMO_CLIMB_TRACK)
	mat_head = create_placed_actor(Rr1Assets.LABEL_DEMO_MAT_TALKING_HEAD, MAT_HEAD_LAYER, Rr1Assets.LABEL_DEMO_MAT_TALKING_HEAD_POSITIONS[0])
	mat_head.reset_when_sound_idle = true
	play_button = create_placed_actor(Rr1Assets.DEMO_PLAY_GAME_BUTTON, PLAY_BUTTON_LAYER, Rr1Assets.DEMO_PLAY_GAME_BUTTON_POSITION)
	play_button.play(Rr1Assets.SheetTrack.FIRST)
	hotspots.add_rect(PLAY_BUTTON_SPOT, PLAY_BUTTON_HOTSPOT)
	start_script(_run_demo)

func exit() -> void:
	stop_sound()

func control_panel_context() -> String:
	return Rr1Module.LABEL_ACTIVITY

func on_hotspot(spot_name: String) -> void:
	if spot_name == PLAY_BUTTON_SPOT:
		finish_demo()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		finish_demo()

func finish_demo() -> void:
	if _finished:
		return
	_finished = true
	stop_sound()
	sequence.cancel()
	module.show_label_play(true)

func _talk(actor: TlcActor, line_index: int) -> bool:
	actor.resume()
	return await say_line(Rr1Assets.LABEL_DEMO_LINES[line_index])

func _resume_until_held(actor: TlcActor) -> bool:
	actor.resume()
	return await sequence.until_held(actor)

func _run_demo() -> void:
	if not await say_line(Rr1Assets.LABEL_ENTRY_LINES[stage.random.randi_range(0, Rr1Assets.LABEL_ENTRY_LINES.size() - 1)]):
		return
	if not await say_line(Rr1Assets.LABEL_ENTRY_FOLLOW_UP_LINE):
		return
	if rules == null:
		finish_demo()
		return
	if not await _talk(dog, 0) or not await sequence.wait_ms(PAUSE_MS):
		return
	walker.resume()
	if not await _talk(mat_head, 1) or not await _talk(mat_head, 2):
		return
	mat_head.hide_actor()
	if not await _resume_until_held(walker):
		return
	mat_head.set_base_position(Rr1Assets.LABEL_DEMO_MAT_TALKING_HEAD_POSITIONS[1])
	walker.resume()
	if not await _talk(mat_head, 3) or not await _talk(mat_head, 4):
		return
	mat_head.hide_actor()
	walker.resume()
	cursor.play(Rr1Assets.SheetTrack.FIRST)
	if not await sequence.until_held(walker) or not await _talk(dog, 5):
		return
	dog.reset()
	walker.resume()
	if not await _talk(mat_head, 6):
		return
	mat_head.hide_actor()
	dog.hide_actor()
	cursor.hide_actor()
	if not await _resume_until_held(walker) or not await _resume_until_held(carry):
		return
	carry.hide_actor()
	dipping_brush.resume()
	if not await _resume_until_held(standing):
		return
	standing.hide_actor()
	dipping_brush.hide_actor()
	climbing_brush.resume()
	if not await _resume_until_held(climbing):
		return
	climbing.hide_actor()
	climbing_brush.hide_actor()
	if not await _resume_until_held(arm):
		return
	arm.hide_actor()
	carry.show_still(DEMO_CARRY_TRACK)
	walker.resume()
	if not await _talk(mat_head, 7):
		return
	if not await _resume_until_held(board.picture(Rr1Assets.LABEL_DEMO_SLOT.x)) or not await sequence.wait_ms(PAUSE_MS):
		return
	if not await _talk(mat_head, 8) or not await _talk(mat_head, 9):
		return
	mat_head.reset()
	for line_index in [10, 11, 12]:
		if not await _talk(dog, line_index):
			return
	finish_demo()

func _on_standing_callback(code: int, _event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.LABEL_CALLBACK_CAN_TAKEN:
		board.set_can_text(Rr1Assets.LABEL_DEMO_HELD_CAN, LabelRules.EMPTY_CAN)

func _on_arm_callback(code: int, _event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.LABEL_CALLBACK_LETTER_PAINTED:
		board.set_slot_text(Rr1Assets.LABEL_DEMO_SLOT.x, Rr1Assets.LABEL_DEMO_SLOT.y, rules.can_letter(Rr1Assets.LABEL_DEMO_HELD_CAN))
