class_name Rr2VowelPondScreen
extends Rr2Screen

enum Phase { IDLE, RESOLVING, ANNOUNCING, OPENING_PANEL, PANEL, LEAVING, TITLE, TEACHING }

const ACTIVITY = "vowel_pond"
const LESSON_HEARD_FLAG = 1
const LEVEL_COMPLETE_FLAG = 2
const WIPE_TICKS = 10
const BUCKET_SPOT_PREFIX = "bucket_"
const LABEL_SPOT_PREFIX = "label_"
const STRIP_SPOT_PREFIX = "strip_"
const SIDE_SPOT_PREFIX = "side_"
const FISH_SPOT = "fish"
const SIGN_SPOT = "sign"
const MOUSE_SPOT = "mouse"
const SKIP_SPOT = "skip"
const RABBIT_SPOT = "rabbit"

var phase = Phase.IDLE
var rules: Rr2VowelPondRules = null
var board: Rr2VowelPondBoard = null
var swimmers: Rr2VowelPondSwimmers = null
var raccoon: Rr2VowelPondRaccoon = null
var resolution: Rr2VowelPondResolution = null
var lessons: Rr2VowelPondLessons = null
var long_praise_due = false

func enter() -> void:
	resolution = Rr2VowelPondResolution.create(self)
	phase = Phase.TITLE
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	if await Rr2VowelPondTitle.run(self):
		_start_play()

func exit() -> void:
	stop_sound()
	if rules == null:
		return
	lessons.release()
	raccoon.release()
	save_progress()

func play_help() -> void:
	if phase == Phase.PANEL:
		_close_mouse()
	if phase == Phase.IDLE:
		lessons.panel_help()

func restart_at_level() -> void:
	reset_sequence()
	stop_sound()
	save_progress()
	_clear_lesson_heard(rules.level)
	_clear_lesson_heard(module.level(ACTIVITY))
	module.session.save()
	_rebuild()

func reset_sequence() -> void:
	sequence.cancel()
	sequence = TlcSequence.create(flow.clock, stage.sound_channel)

func start_round(repeat_group: bool = false, blanks: bool = true) -> void:
	phase = Phase.RESOLVING
	if await lay_out_round(rules.new_round.bind(repeat_group), blanks):
		begin_round()

func lay_out_round(build: Callable, blanks: bool = true) -> bool:
	raccoon.stop()
	swimmers.clear()
	board.wipe()
	if not build.call():
		push_error("Rr2VowelPondScreen: the word tables cannot fill a round at level " + str(rules.level))
		_leave()
		return false
	if blanks and not await sequence.wait_ticks(WIPE_TICKS):
		return false
	board.show_all()
	return true

func begin_round() -> void:
	if rules.level == Rr2VowelPondRules.PAIR_LEVEL:
		swimmers.spawn()
		phase = Phase.IDLE
	else:
		announce()

func announce() -> void:
	_run_announcement(Rr2VowelPondScripts.ANNOUNCEMENT if speaks() else Rr2VowelPondScripts.SILENT_ANNOUNCEMENT, 1)

func sound_lines(side: int) -> Dictionary:
	var vowel = rules.vowel()
	var long_sound = rules.is_long(side)
	var vowel_name = Rr2Assets.VOWEL_POND_VOWEL_NAME_SPEECH[vowel]
	var lines = {
		Rr2VowelPondScripts.KIND: Rr2Assets.VOWEL_POND_LONG_SPEECH if long_sound else Rr2Assets.VOWEL_POND_SHORT_SPEECH,
		Rr2VowelPondScripts.NAME: vowel_name,
		Rr2VowelPondScripts.SOUND: vowel_name if long_sound else Rr2Assets.VOWEL_POND_SHORT_VOWEL_SPEECH[vowel],
		Rr2VowelPondScripts.PHRASE: Rr2Assets.VOWEL_POND_PHRASE_SPEECH,
	}
	if rules.target_sound_id() >= 0:
		lines[Rr2VowelPondScripts.TARGET] = Rr2Assets.vowel_pond_sound(rules.target_sound_id())
	return lines

func finish_resolution() -> void:
	phase = Phase.IDLE
	if speaks():
		board.play_face(Rr2VowelPondBoard.Face.TALK, Rr2VowelPondScripts.SETTLED_FACE_TRACK)

func advance_level() -> void:
	save_progress()
	module.session.set_level(module.session.active_profile, ACTIVITY, rules.next_level())
	module.session.save()
	_rebuild()

func save_progress() -> void:
	var session = module.session
	var profile_name = session.active_profile
	session.set_score(profile_name, ACTIVITY, rules.level, rules.correct_count, rules.try_count)
	session.set_item_count(profile_name, ACTIVITY, rules.level, rules.item_count)
	session.set_gem_count(profile_name, ACTIVITY, rules.level, rules.gem_count)
	var flags = session.activity_flags(profile_name, ACTIVITY, rules.level) & ~LEVEL_COMPLETE_FLAG
	if rules.level_complete:
		flags |= LEVEL_COMPLETE_FLAG
	session.set_activity_flags(profile_name, ACTIVITY, rules.level, flags)
	session.save()

func play_effect(key: String) -> void:
	_play(key, TlcSoundChannel.Category.EFFECT)

func play_effect_if_idle(key: String) -> void:
	if not sound_channel().is_playing():
		play_effect(key)

func play_speech(key: String) -> void:
	_play(key, TlcSoundChannel.Category.SPEECH)

func on_sheet_callback(code: int, event: TlcAnimationEvent) -> void:
	if code != Rr2Assets.VOWEL_POND_EFFECT_CALLBACK:
		return
	var sound_id = event.offset_x
	var choices = Rr2Assets.VOWEL_POND_RANDOM_CALLBACK_SOUNDS
	if sound_id == choices[0]:
		sound_id = choices[stage.random.randi() % choices.size()]
	play_effect(Rr2Assets.vowel_pond_sound(sound_id))

func on_tick() -> void:
	if board == null:
		return
	if phase == Phase.PANEL and is_top_screen():
		_close_mouse()
	swimmers.tick(phase == Phase.IDLE and is_top_screen(), phase == Phase.ANNOUNCING or phase == Phase.TEACHING)
	raccoon.tick()
	board.tick(phase == Phase.IDLE)
	lessons.tick()

func options_spot() -> String:
	return MOUSE_SPOT

func can_toggle_options() -> bool:
	return super() and phase == Phase.IDLE

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		_skip()
		return
	if phase != Phase.IDLE:
		return
	if spot_name == RABBIT_SPOT:
		lessons.repeat_instructions()
		return
	var pair_level = rules.level == Rr2VowelPondRules.PAIR_LEVEL
	if spot_name == MOUSE_SPOT:
		_open_control_panel()
	elif spot_name == SIGN_SPOT:
		if not pair_level and speaks():
			announce()
	elif spot_name == FISH_SPOT:
		if pair_level:
			lessons.explain_fish_click()
		else:
			_net(1)
	elif spot_name.begins_with(BUCKET_SPOT_PREFIX):
		_net(spot_name.trim_prefix(BUCKET_SPOT_PREFIX).to_int())
	elif spot_name.begins_with(LABEL_SPOT_PREFIX):
		_name_sound(spot_name.trim_prefix(LABEL_SPOT_PREFIX).to_int())
	elif spot_name.begins_with(STRIP_SPOT_PREFIX):
		_touch_strip(spot_name.trim_prefix(STRIP_SPOT_PREFIX).to_int())
	elif spot_name.begins_with(SIDE_SPOT_PREFIX):
		swimmers.let_go()

func on_key(keycode: Key) -> void:
	var enter_key = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if phase == Phase.ANNOUNCING or phase == Phase.TEACHING or phase == Phase.TITLE:
		if keycode == KEY_ESCAPE:
			_leave()
		elif enter_key:
			_skip()
		return
	if phase != Phase.IDLE:
		return
	var pair_level = rules.level == Rr2VowelPondRules.PAIR_LEVEL
	if keycode == KEY_ESCAPE:
		_leave()
	elif keycode == KEY_LEFT:
		_net(1)
	elif keycode == KEY_RIGHT:
		_net(2)
	elif enter_key and not pair_level:
		_net(1)
	elif keycode == KEY_R:
		lessons.repeat_instructions()

func _start_play() -> void:
	reset_sequence()
	stop_sound()
	release_owned_nodes()
	hotspots.clear()
	_build_play()

func _build_play() -> void:
	var session = module.session
	var profile_name = session.active_profile
	var level = module.level(ACTIVITY)
	var flags = session.activity_flags(profile_name, ACTIVITY, level)
	rules = Rr2VowelPondRules.create(level, module.words(), stage.random)
	rules.load_progress(session.correct_count(profile_name, ACTIVITY, level), session.try_count(profile_name, ACTIVITY, level), session.item_count(profile_name, ACTIVITY, level), session.gem_count(profile_name, ACTIVITY, level), flags & LEVEL_COMPLETE_FLAG != 0)
	show_scene(Rr2Assets.VOWEL_POND_PLAY_PALETTES[level], Rr2Assets.VOWEL_POND_PLAY_BACKGROUNDS[level])
	board = Rr2VowelPondBoard.create(self, level)
	swimmers = Rr2VowelPondSwimmers.create(self)
	raccoon = Rr2VowelPondRaccoon.create(self)
	lessons = Rr2VowelPondLessons.create(self)
	long_praise_due = false
	_add_hotspots()
	if flags & LESSON_HEARD_FLAG != 0 or not speaks():
		start_round(false, false)
		return
	session.set_activity_flags(profile_name, ACTIVITY, level, flags | LESSON_HEARD_FLAG)
	session.save()
	long_praise_due = true
	lessons.run_lesson()

func _rebuild() -> void:
	lessons.release()
	raccoon.release()
	release_owned_nodes()
	hotspots.clear()
	_build_play()

func _add_hotspots() -> void:
	var side_count = board.side_count
	for ii in side_count:
		hotspots.add_rect(BUCKET_SPOT_PREFIX + str(ii + 1), Rr2Assets.VOWEL_POND_BUCKET_SPOTS[ii])
		hotspots.add_rect(LABEL_SPOT_PREFIX + str(ii + 1), Rr2Assets.VOWEL_POND_LABEL_SPOTS[ii])
	hotspots.add_rect(FISH_SPOT, Rr2Assets.VOWEL_POND_FISH_SPOT)
	for ii in Rr2Assets.VOWEL_POND_STRIP_SPOTS.size():
		hotspots.add_rect(STRIP_SPOT_PREFIX + str(ii), Rr2Assets.VOWEL_POND_STRIP_SPOTS[ii])
		hotspots.add_rect(SIDE_SPOT_PREFIX + str(ii), Rr2Assets.VOWEL_POND_SIDE_SPOTS[ii])
	hotspots.add_rect(SIGN_SPOT, Rr2Assets.VOWEL_POND_SIGN_SPOT)
	hotspots.add_rect(RABBIT_SPOT, Rr2Assets.VOWEL_POND_RABBIT_SPOT)
	hotspots.add_rect(MOUSE_SPOT, Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[Rr2Assets.Activity.VOWEL_POND])

func _touch_strip(strip_index: int) -> void:
	if swimmers.fish == null:
		return
	var tail_strip = 0 if swimmers.fish.from_left else 1
	if strip_index != tail_strip:
		swimmers.let_go()
	elif rules.level != Rr2VowelPondRules.PAIR_LEVEL:
		_net(1)

func _net(side: int) -> void:
	if not swimmers.is_waiting():
		return
	var outcome = rules.catch_fish(side)
	if outcome == Rr2VowelPondRules.Outcome.IGNORED:
		return
	phase = Phase.RESOLVING
	save_progress()
	resolution.run(side, outcome)

func _name_sound(side: int) -> void:
	if speaks():
		_run_announcement(Rr2VowelPondScripts.LABEL_NAMING, side)

func _skip() -> void:
	if phase == Phase.TITLE:
		_start_play()
		return
	if phase == Phase.TEACHING:
		lessons.skip()
		return
	if phase != Phase.ANNOUNCING:
		return
	raccoon.rest()
	stop_sound()
	_finish_announcement()

func _run_announcement(steps: Array, side: int) -> void:
	phase = Phase.ANNOUNCING
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	if await raccoon.run(steps, sound_lines(side)):
		_finish_announcement()

func _finish_announcement() -> void:
	hotspots.remove(SKIP_SPOT)
	swimmers.ensure_fish()
	phase = Phase.IDLE
	if speaks():
		board.play_face(Rr2VowelPondBoard.Face.BLINK, Rr2Assets.SheetTrack.FIRST)

func speaks() -> bool:
	var channel: TlcSoundChannel = sound_channel()
	return not channel.is_category_muted(TlcSoundChannel.Category.SPEECH)

func _open_control_panel() -> void:
	phase = Phase.OPENING_PANEL
	raccoon.rest()
	stop_sound()
	_set_mouse_layer(Rr2Assets.VOWEL_POND_MOUSE_PLAYING_LAYER)
	board.mouse.play(Rr2Assets.SheetTrack.FIRST)
	if not await sequence.until_held(board.mouse):
		return
	save_progress()
	phase = Phase.PANEL
	module.open_control_panel(ACTIVITY)

func _close_mouse() -> void:
	_set_mouse_layer(Rr2Assets.VOWEL_POND_MOUSE_LAYER)
	board.mouse.show_still(Rr2Assets.SheetTrack.FIRST)
	phase = Phase.IDLE

func _set_mouse_layer(layer: int) -> void:
	board.mouse.layer = layer
	stage.change_actor_layer(board.mouse)

func _leave() -> void:
	phase = Phase.LEAVING
	stop_sound()
	module.show_main_menu()

func _clear_lesson_heard(level: int) -> void:
	var session = module.session
	var flags = session.activity_flags(session.active_profile, ACTIVITY, level)
	session.set_activity_flags(session.active_profile, ACTIVITY, level, flags & ~LESSON_HEARD_FLAG)

func _play(key: String, category: TlcSoundChannel.Category) -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null or channel.is_category_muted(category):
		return
	channel.stop()
	channel.play(key, LINE_PRIORITY, category)
