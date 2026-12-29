class_name Rr2DanceScreen
extends Rr2Screen

enum Phase { IDLE, DEMO, PLAY, PRAISING, DANCING, CELEBRATING, OPENING_PANEL, PANEL, LEAVING }

const ACTIVITY = "dance"
const DEMO_SEEN_FLAG = 1
const LEVEL_COMPLETE_FLAG = 2
const SKIP_SPOT = "skip"
const QUIET_SPOT = "quiet"
const RABBIT_SPOT = "rabbit"
const BOARD_SPOT = "alphabet_board"

var phase = Phase.IDLE
var rules: Rr2DanceRules = null
var board: Rr2DanceBoard = null
var troupe: Rr2DanceTroupe = null
var rabbit: Rr2DanceRabbit = null
var demo: Rr2DanceDemo = null
var celebration: Rr2DanceCelebration = null
var demo_praise_owed = false
var _after_demo_due = false
var _lines_open = false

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
	if phase == Phase.PLAY:
		rabbit.speak_panel_help(rules.level)
		_open_lines()

func restart_at_level() -> void:
	stop_sound()
	save_progress()
	rules.level = module.level(ACTIVITY)
	_clear_demo_seen(rules.level)
	rules.clear_marks()
	demo_praise_owed = false
	_load_progress()
	start_round()

func start_round() -> void:
	_dismiss_sequences()
	var previous_level = rules.level
	if rules.gem_count >= Rr2DanceRules.GEMS_PER_LEVEL:
		rules.clear_marks()
	if rules.prepare_round():
		_move_up_from(previous_level)
	var demo_due = _is_demo_due()
	if demo_due:
		rules.clear_marks()
	rules.scored = not demo_due
	_mark_demo_seen()
	rules.deal()
	troupe.deal()
	board.reset()
	board.show_level(rules.level)
	board.show_letters(rules)
	board.show_signs(rules)
	board.show_rewards(rules.item_count, rules.gem_count)
	rabbit.rest()
	save_progress()
	if demo_due:
		_start_demo()
	else:
		_start_play()

func refresh_dancers() -> void:
	troupe.refresh()
	board.show_signs(rules)

func save_progress() -> void:
	_save_record(rules.level)

func play_effect(key: String) -> void:
	_play(key, TlcSoundChannel.Category.EFFECT)

func play_speech(key: String) -> void:
	_play(key, TlcSoundChannel.Category.SPEECH)

func on_tick() -> void:
	if phase != Phase.PANEL and not is_top_screen():
		return
	match phase:
		Phase.DEMO:
			if demo.tick():
				_end_round()
		Phase.PLAY:
			rabbit.tick()
			if _lines_open and not rabbit.is_speaking():
				_close_lines()
		Phase.PRAISING:
			if rabbit.is_praise_held() and not sound_channel().is_playing():
				_start_dancing()
		Phase.DANCING:
			rabbit.tick()
			if troupe.is_dance_over() and not sound_channel().is_playing():
				_start_celebration()
		Phase.CELEBRATING:
			rabbit.tick()
			if celebration.tick():
				_end_round()
		Phase.OPENING_PANEL:
			if board.mouse.state == TlcActor.ActorState.HELD:
				save_progress()
				phase = Phase.PANEL
				module.open_control_panel(ACTIVITY)
		Phase.PANEL:
			if is_top_screen():
				_close_mouse()

func options_spot() -> String:
	return Rr2DanceBoard.MOUSE_SPOT

func can_toggle_options() -> bool:
	return super() and phase == Phase.PLAY

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		if _is_skippable():
			_end_round()
		return
	if phase != Phase.PLAY:
		return
	if spot_name == QUIET_SPOT:
		stop_sound()
		rabbit.rest()
		_close_lines()
	elif spot_name == RABBIT_SPOT or spot_name == BOARD_SPOT:
		_start_help()
	elif spot_name == Rr2DanceBoard.HEN_SPOT:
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
	elif enter_key and _is_skippable():
		_end_round()
	elif phase != Phase.PLAY:
		return
	elif keycode == KEY_R:
		_start_help()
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
	refresh_dancers()
	if action == Rr2DanceRules.Action.SAY or action == Rr2DanceRules.Action.SELECT:
		if not rabbit.is_speaking():
			_say_name()
	elif action == Rr2DanceRules.Action.PLACE:
		_finish_placement()

func _finish_placement() -> void:
	if not rabbit.is_speaking():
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
	_lines_open = false
	_cover_screen(SKIP_SPOT)
	rabbit.praise()
	play_speech(Rr2Assets.DANCE_PRAISE_SPEECH[rules.dance / Rr2Assets.DANCE_MUSIC_VARIANTS])

func _start_dancing() -> void:
	phase = Phase.DANCING
	troupe.start_dancing(rules.dance / Rr2Assets.DANCE_MUSIC_VARIANTS)
	rabbit.dance()
	play_effect(Rr2Assets.dance_music(rules.dance))

func _start_demo() -> void:
	phase = Phase.DEMO
	_after_demo_due = true
	demo_praise_owed = rules.item_count < Rr2DanceRules.ITEMS_PER_GEM - 1
	_cover_screen(SKIP_SPOT)
	rabbit.hide()
	demo = Rr2DanceDemo.create(self)

func _start_play() -> void:
	phase = Phase.PLAY
	_close_lines()
	if _after_demo_due:
		_after_demo_due = false
		rabbit.speak_after_demo()
		_open_lines()

func _start_help() -> void:
	rabbit.speak_help()
	_open_lines()

func _open_lines() -> void:
	_lines_open = true
	_cover_screen(QUIET_SPOT)

func _close_lines() -> void:
	_lines_open = false
	hotspots.clear()
	board.add_hotspots()
	hotspots.add_rect(RABBIT_SPOT, Rr2Assets.DANCE_RABBIT_HOTSPOT)
	hotspots.add_rect(BOARD_SPOT, Rr2Assets.DANCE_BOARD_HOTSPOT)

func _cover_screen(spot_name: String) -> void:
	hotspots.clear()
	hotspots.add_rect(spot_name, FULL_SCREEN)

func _start_celebration() -> void:
	phase = Phase.CELEBRATING
	celebration = Rr2DanceCelebration.create(self)

func _is_skippable() -> bool:
	return phase == Phase.DEMO or phase == Phase.PRAISING or phase == Phase.DANCING or phase == Phase.CELEBRATING

func _end_round() -> void:
	stop_sound()
	start_round()

func _dismiss_sequences() -> void:
	if demo != null:
		demo.finish()
		demo = null
	if celebration != null:
		celebration.finish()
		celebration = null

func _touch() -> void:
	if rules.level_complete:
		rules.touch()
		save_progress()

func _open_control_panel() -> void:
	phase = Phase.OPENING_PANEL
	stop_sound()
	rabbit.hold_still()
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

func _is_demo_due() -> bool:
	var session = module.session
	var profile_name = session.active_profile
	var flags = session.activity_flags(profile_name, ACTIVITY, rules.level)
	return session.speech_enabled(profile_name) and flags & DEMO_SEEN_FLAG == 0

func _mark_demo_seen() -> void:
	var session = module.session
	var flags = session.activity_flags(session.active_profile, ACTIVITY, rules.level)
	session.set_activity_flags(session.active_profile, ACTIVITY, rules.level, flags | DEMO_SEEN_FLAG)

func _play(key: String, category: TlcSoundChannel.Category) -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null or not is_top_screen():
		return
	channel.stop()
	if not channel.is_category_muted(category):
		channel.play(key, LINE_PRIORITY, category)
