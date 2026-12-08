class_name Rr2DanceScreen
extends Rr2Screen

enum Phase { IDLE, PLAY, PRAISING, DANCING, OPENING_PANEL, PANEL, LEAVING }

const ACTIVITY = "dance"
const DEMO_SEEN_FLAG = 1
const LEVEL_COMPLETE_FLAG = 2
const SKIP_SPOT = "skip"

var phase = Phase.IDLE
var rules: Rr2DanceRules = null
var board: Rr2DanceBoard = null
var troupe: Rr2DanceTroupe = null
var rabbit: Rr2DanceRabbit = null

func enter() -> void:
	show_scene(Rr2Assets.DANCE_PLAY_PALETTE, Rr2Assets.DANCE_PLAY_BACKGROUND)
	stage.set_actor_step_milliseconds(Rr2Assets.DANCE_STEP_MILLISECONDS)
	stop_sound()
	rules = Rr2DanceRules.create(module.level(ACTIVITY), module.words(), stage.random)
	_load_progress()
	rabbit = Rr2DanceRabbit.create(self)
	board = Rr2DanceBoard.create(self)
	troupe = Rr2DanceTroupe.create(self)
	start_round()

func exit() -> void:
	stop_sound()
	stage.set_actor_step_ticks(1)
	if rules == null:
		return
	board.release()
	save_progress()

func play_help() -> void:
	if phase == Phase.PANEL:
		_close_mouse()

func restart_at_level() -> void:
	stop_sound()
	save_progress()
	rules.level = module.level(ACTIVITY)
	_clear_demo_seen(rules.level)
	rules.clear_marks()
	_load_progress()
	start_round()

func start_round() -> void:
	var previous_level = rules.level
	if rules.gem_count >= Rr2DanceRules.GEMS_PER_LEVEL:
		rules.clear_marks()
	if rules.prepare_round():
		_move_up_from(previous_level)
	rules.deal()
	troupe.deal()
	board.reset()
	board.show_level(rules.level)
	board.show_letters(rules)
	board.show_signs(rules)
	board.show_rewards(rules.item_count, rules.gem_count)
	rabbit.rest()
	hotspots.clear()
	board.add_hotspots()
	phase = Phase.PLAY
	save_progress()

func save_progress() -> void:
	_save_record(rules.level)

func play_effect(key: String) -> void:
	_play(key, TlcSoundChannel.Category.EFFECT)

func play_speech(key: String) -> void:
	_play(key, TlcSoundChannel.Category.SPEECH)

func on_tick() -> void:
	match phase:
		Phase.PLAY:
			rabbit.tick()
		Phase.PRAISING:
			if rabbit.is_praise_held() and not sound_channel().is_playing():
				_start_dancing()
		Phase.DANCING:
			rabbit.tick()
			if troupe.is_dance_over() and not sound_channel().is_playing():
				_skip_round_end()
		Phase.OPENING_PANEL:
			if board.mouse.state == TlcActor.ActorState.HELD:
				save_progress()
				phase = Phase.PANEL
				module.open_control_panel(ACTIVITY)
		Phase.PANEL:
			if is_top_screen():
				_close_mouse()

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		if _is_round_over():
			_skip_round_end()
		return
	if phase != Phase.PLAY:
		return
	if spot_name == Rr2DanceBoard.HEN_SPOT:
		play_effect(Rr2Assets.DANCE_HEN_EFFECT)
	elif spot_name == Rr2DanceBoard.MOUSE_SPOT:
		_open_control_panel()
	elif spot_name.begins_with(Rr2DanceBoard.BALE_SPOT_PREFIX):
		_touch()
		_perform(rules.press_bale(spot_name.trim_prefix(Rr2DanceBoard.BALE_SPOT_PREFIX).to_int()))
	elif spot_name.begins_with(Rr2DanceBoard.FLOOR_SPOT_PREFIX):
		_touch()
		_perform(rules.press_floor(spot_name.trim_prefix(Rr2DanceBoard.FLOOR_SPOT_PREFIX).to_int()))

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	var enter_key = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if keycode == KEY_ESCAPE:
		_leave()
	elif enter_key and _is_round_over():
		_skip_round_end()
	elif phase != Phase.PLAY:
		return
	elif enter_key:
		_perform(rules.confirm())
	elif keycode == KEY_LEFT:
		_perform(rules.step(-1))
	elif keycode == KEY_RIGHT:
		_perform(rules.step(1))
	elif keycode == KEY_UP:
		_perform(rules.lift())
	elif keycode == KEY_DOWN:
		_perform(rules.lower())

func _perform(action: Rr2DanceRules.Action) -> void:
	if action == Rr2DanceRules.Action.NONE:
		return
	troupe.refresh()
	board.show_signs(rules)
	if action == Rr2DanceRules.Action.SAY or action == Rr2DanceRules.Action.SELECT:
		_say_name()
	elif action == Rr2DanceRules.Action.PLACE:
		_finish_placement()

func _finish_placement() -> void:
	play_effect(Rr2Assets.DANCE_PLACED_EFFECT)
	if rules.last_placement == Rr2DanceRules.Placement.RIGHT:
		_win_round()
	elif rules.last_placement == Rr2DanceRules.Placement.WRONG:
		troupe.cheer()
		save_progress()

func _say_name() -> void:
	var key = Rr2Assets.dance_name_sound(rules.level, rules.dancers[rules.selected].sound_key_index)
	play_speech(key)
	rabbit.say_name(key)

func _win_round() -> void:
	phase = Phase.PRAISING
	save_progress()
	board.show_rewards(rules.item_count, rules.gem_count)
	hotspots.clear()
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	rabbit.praise()
	play_speech(Rr2Assets.DANCE_PRAISE_SPEECH[rules.dance / Rr2Assets.DANCE_MUSIC_VARIANTS])

func _start_dancing() -> void:
	phase = Phase.DANCING
	troupe.start_dancing(rules.dance / Rr2Assets.DANCE_MUSIC_VARIANTS)
	rabbit.dance()
	play_effect(Rr2Assets.dance_music(rules.dance))

func _is_round_over() -> bool:
	return phase == Phase.PRAISING or phase == Phase.DANCING

func _skip_round_end() -> void:
	stop_sound()
	start_round()

func _touch() -> void:
	if rules.level_complete:
		rules.touch()
		save_progress()

func _open_control_panel() -> void:
	phase = Phase.OPENING_PANEL
	stop_sound()
	rabbit.face_panel()
	board.mouse.play(Rr2Assets.DANCE_MOUSE_PRESSED_TRACK)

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
	_clear_demo_seen(next_level)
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

func _clear_demo_seen(level_index: int) -> void:
	var session = module.session
	var flags = session.activity_flags(session.active_profile, ACTIVITY, level_index)
	session.set_activity_flags(session.active_profile, ACTIVITY, level_index, flags & ~DEMO_SEEN_FLAG)
	session.save()

func _play(key: String, category: TlcSoundChannel.Category) -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null:
		return
	channel.stop()
	if not channel.is_category_muted(category):
		channel.play(key, LINE_PRIORITY, category)
