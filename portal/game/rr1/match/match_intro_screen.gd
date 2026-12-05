extends Rr1Screen

const DEMO_LAYER = 5
const PLAY_BUTTON_LAYER = 99
const PLAY_BUTTON_SPOT = "play_game"
const PLAY_BUTTON_HOTSPOT = Rect2i(400, 350, 81, 25)
const FIRST_SLOT = 3
const SECOND_SLOT = 0
const DEMO_CARD_PRIORITY = 10
const POINT_DELAY_MS = 500
const ANIMATE_DELAY_MS = 500
const FINISH_DELAY_MS = 2000

var level = Rr1Session.MIN_LEVEL
var group_index = Rr1Words.NO_GROUP
var rules: MatchRules = null
var board: MatchBoard = null
var mat: TlcActor = null
var body: TlcActor = null
var head: TlcActor = null
var play_button: TlcActor = null
var _finished = false

func enter() -> void:
	show_scene(Rr1Assets.MATCH_PALETTE, Rr1Assets.MATCH_BACKGROUND)
	level = module.match_level()
	var words = module.words()
	group_index = words.random_group(stage.random)
	var records = Rr1Words.pick_records(words.group(group_index), MatchRules.PAIR_COUNT, stage.random)
	board = MatchBoard.create(self)
	if not records.is_empty():
		rules = MatchRules.demo_round(level, records[0], FIRST_SLOT, SECOND_SLOT)
		board.deal(rules)
	mat = create_placed_actor(Rr1Assets.MATCH_MAT, DEMO_LAYER, Rr1Assets.MATCH_MAT_POSITION)
	mat.play(Rr1Assets.SheetTrack.FIRST)
	body = create_placed_actor(Rr1Assets.MATCH_RABBIT_POINTING_BODY, DEMO_LAYER, Rr1Assets.MATCH_RABBIT_BODY_POSITION)
	body.play(Rr1Assets.SheetTrack.FIRST)
	head = create_placed_actor(Rr1Assets.MATCH_RABBIT_TALKING_HEAD, DEMO_LAYER, Rr1Assets.MATCH_RABBIT_TALKING_HEAD_POSITION)
	head.reset_when_sound_idle = true
	head.show_still(Rr1Assets.MatchRabbitHeadTrack.FIRST)
	play_button = create_placed_actor(Rr1Assets.DEMO_PLAY_GAME_BUTTON, PLAY_BUTTON_LAYER, Rr1Assets.DEMO_PLAY_GAME_BUTTON_POSITION)
	play_button.play(Rr1Assets.SheetTrack.FIRST)
	hotspots.add_rect(PLAY_BUTTON_SPOT, PLAY_BUTTON_HOTSPOT)
	start_line(Rr1Assets.MATCH_ENTRY_LINES[stage.random.randi_range(0, Rr1Assets.MATCH_ENTRY_LINES.size() - 1)])
	start_script(_run_demo)

func exit() -> void:
	stop_sound()

func control_panel_context() -> String:
	return Rr1Module.MATCH_ACTIVITY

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
	module.show_match_play(group_index)

func _run_demo() -> void:
	if not await sequence.until_sound_idle():
		return
	if rules == null:
		finish_demo()
		return
	var level_index = level - 1
	head.resume()
	if not await say_line(Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[level_index]):
		return
	head.resume()
	start_line(Rr1Assets.MATCH_LEVEL_HINTS[level_index])
	if not await sequence.wait_ms(POINT_DELAY_MS):
		return
	body.resume()
	if not await sequence.until_held(body):
		return
	if not await sequence.until_sound_idle():
		return
	if not await _open_card(FIRST_SLOT, 0):
		return
	body.resume()
	if not await sequence.until_held(body):
		return
	if not await _open_card(SECOND_SLOT, 1):
		return
	if not await sequence.wait_ms(ANIMATE_DELAY_MS):
		return
	board.animate_picture(SECOND_SLOT)
	board.animate_picture(FIRST_SLOT)
	if not await sequence.until(func(): return board.is_picture_settled(FIRST_SLOT) and board.is_picture_settled(SECOND_SLOT)):
		return
	board.remove(FIRST_SLOT)
	board.remove(SECOND_SLOT)
	if not await sequence.wait_ms(FINISH_DELAY_MS):
		return
	finish_demo()

func _open_card(slot: int, opener: int) -> bool:
	board.open(slot, opener)
	if not await sequence.until_held(board.door(slot)):
		return false
	return await sequence.say(MatchRules.card_sound(rules.card_at(slot), level), DEMO_CARD_PRIORITY)
