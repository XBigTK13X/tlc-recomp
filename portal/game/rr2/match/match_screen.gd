class_name Rr2MatchScreen
extends Rr2Screen

enum Phase { IDLE, PLAY, CLEARED, OPENING_PANEL, PANEL, LEAVING }

const ACTIVITY = "match"
const DEMO_HEARD_FLAG = 1
const LEVEL_COMPLETE_FLAG = 2
const SKIP_SPOT = "skip"
const CURSOR_STEPS = {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}

var phase = Phase.IDLE
var rules: Rr2MatchRules = null
var board: Rr2MatchBoard = null
var moles: Rr2MatchMoles = null
var rabbit: Rr2MatchRabbit = null

func enter() -> void:
	show_scene(Rr2Assets.MATCH_PLAY_PALETTE, Rr2Assets.MATCH_PLAY_BACKGROUND)
	stop_sound()
	rules = Rr2MatchRules.create(module.level(ACTIVITY), module.words(), stage.random)
	_load_progress()
	rabbit = Rr2MatchRabbit.create(self)
	moles = Rr2MatchMoles.create(self)
	board = Rr2MatchBoard.create(self)
	rabbit.rest()
	start_board()

func exit() -> void:
	stop_sound()
	if rules == null:
		return
	moles.release()
	save_progress()

func play_help() -> void:
	if phase == Phase.PANEL:
		_close_mouse()

func restart_at_level() -> void:
	stop_sound()
	save_progress()
	if phase == Phase.PANEL:
		_close_mouse()
	rules.level = module.level(ACTIVITY)
	_clear_demo_heard(rules.level)
	_load_progress()
	rabbit.rest()
	start_board()

func start_board() -> void:
	var previous_level = rules.level
	if rules.prepare_board():
		_move_up_from(previous_level)
	rules.deal()
	moles.deal()
	board.show_level(rules.level)
	board.show_rewards(rules.item_count, rules.gem_count)
	board.set_cursor(rules.cursor)
	hotspots.clear()
	board.add_hotspots()
	phase = Phase.PLAY
	save_progress()

func save_progress() -> void:
	_save_record(rules.level)

func say_word(card_index: int) -> void:
	var key = Rr2Assets.match_speech(rules.cards[card_index].sound_id)
	play_speech(key)
	rabbit.talk(Rr2Assets.MATCH_RABBIT_WORD_TRACK, key)

func play_effect(key: String) -> void:
	_play(key, TlcSoundChannel.Category.EFFECT)

func play_speech(key: String) -> void:
	_play(key, TlcSoundChannel.Category.SPEECH)

func on_tick() -> void:
	match phase:
		Phase.PLAY:
			if moles.tick():
				_resolve()
			rabbit.tick()
		Phase.CLEARED:
			rabbit.tick()
			if not sound_channel().is_playing():
				start_board()
		Phase.OPENING_PANEL:
			if board.mouse.state == TlcActor.ActorState.HELD or rabbit.idler.state == TlcActor.ActorState.HELD:
				save_progress()
				phase = Phase.PANEL
				module.open_control_panel(ACTIVITY)
		Phase.PANEL:
			if is_top_screen():
				_close_mouse()

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.CLEARED and spot_name == SKIP_SPOT:
		start_board()
		return
	if phase != Phase.PLAY:
		return
	if spot_name == Rr2MatchBoard.SIGN_SPOT:
		play_speech(Rr2Assets.MATCH_SIGN_SPEECH[rules.level])
	elif spot_name == Rr2MatchBoard.MOUSE_SPOT:
		_open_control_panel()
	elif spot_name.begins_with(Rr2MatchBoard.CARD_SPOT_PREFIX):
		_click_card(spot_name.trim_prefix(Rr2MatchBoard.CARD_SPOT_PREFIX).to_int())

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	var enter_key = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if keycode == KEY_ESCAPE:
		_leave()
	elif phase == Phase.CLEARED and enter_key:
		start_board()
	elif phase != Phase.PLAY:
		return
	elif enter_key:
		_pick(rules.cursor)
	elif CURSOR_STEPS.has(keycode):
		var step: Vector2i = CURSOR_STEPS[keycode]
		if rules.move_cursor(step.x, step.y):
			board.set_cursor(rules.cursor)

func _click_card(card_index: int) -> void:
	rules.touch()
	save_progress()
	rules.set_cursor(card_index)
	board.set_cursor(card_index)
	_pick(card_index)

func _pick(card_index: int) -> void:
	if rules.all_claimed():
		_resolve()
		return
	if rules.has_two_up():
		_resolve()
	if not rules.pick(card_index):
		return
	play_effect(Rr2Assets.MATCH_PICK_EFFECTS[rules.level])
	moles.rise(card_index)

func _resolve() -> void:
	if moles.resolve() != Rr2MatchRules.Outcome.NONE and rules.is_cleared():
		_clear_board()

func _clear_board() -> void:
	phase = Phase.CLEARED
	rules.clear_board()
	save_progress()
	board.show_rewards(rules.item_count, rules.gem_count)
	play_effect(Rr2Assets.MATCH_SNAILS_EFFECT)
	hotspots.clear()
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)

func _open_control_panel() -> void:
	phase = Phase.OPENING_PANEL
	stop_sound()
	rabbit.face_panel()
	board.mouse.play(Rr2Assets.MATCH_MOUSE_PRESSED_TRACK)

func _close_mouse() -> void:
	board.mouse.show_still(Rr2Assets.SheetTrack.FIRST)
	rabbit.rest()
	phase = Phase.PLAY

func _leave() -> void:
	phase = Phase.LEAVING
	stop_sound()
	module.show_main_menu()

func _move_up_from(previous_level: int) -> void:
	var next_level = rules.level
	_save_record(previous_level)
	module.session.set_level(module.session.active_profile, ACTIVITY, next_level)
	_clear_demo_heard(next_level)
	_load_progress()
	rules.item_count = 0
	rules.gem_count = 0

func _load_progress() -> void:
	var session = module.session
	var profile_name = session.active_profile
	var correct = session.correct_count(profile_name, ACTIVITY, rules.level)
	var tries = session.try_count(profile_name, ACTIVITY, rules.level)
	var items = session.item_count(profile_name, ACTIVITY, rules.level)
	var gems = session.gem_count(profile_name, ACTIVITY, rules.level)
	var complete = session.activity_flags(profile_name, ACTIVITY, rules.level) & LEVEL_COMPLETE_FLAG != 0
	rules.load_progress(correct, tries, items, gems, complete)

func _save_record(level_index: int) -> void:
	var session = module.session
	var profile_name = session.active_profile
	session.set_score(profile_name, ACTIVITY, level_index, rules.correct_count, rules.try_count)
	session.set_item_count(profile_name, ACTIVITY, level_index, rules.item_count)
	session.set_gem_count(profile_name, ACTIVITY, level_index, rules.gem_count)
	var flags = session.activity_flags(profile_name, ACTIVITY, level_index) & ~LEVEL_COMPLETE_FLAG
	if rules.level_complete:
		flags |= LEVEL_COMPLETE_FLAG
	session.set_activity_flags(profile_name, ACTIVITY, level_index, flags)
	session.save()

func _clear_demo_heard(level_index: int) -> void:
	var session = module.session
	var flags = session.activity_flags(session.active_profile, ACTIVITY, level_index)
	session.set_activity_flags(session.active_profile, ACTIVITY, level_index, flags & ~DEMO_HEARD_FLAG)
	session.save()

func _play(key: String, category: TlcSoundChannel.Category) -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null:
		return
	channel.stop()
	if not channel.is_category_muted(category):
		channel.play(key, LINE_PRIORITY, category)
