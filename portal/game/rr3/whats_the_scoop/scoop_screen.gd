class_name Rr3ScoopScreen
extends Rr3Screen

enum Phase { ENTERING, BUSY, WAITING, DIALOG, LEAVING }

const DESK_SPOT_PREFIX = "desk"
const REPORTER_SPOT_PREFIX = "reporter"
const PHRASE_SPOT = "phrase"
const BACK_SPOT = "back"
const NO_CHOICE = -1

var restarted = false
var phase: Phase = Phase.ENTERING
var words: Rr3Words = null
var rules: Rr3ScoopRules = null
var board: Rr3ScoopBoard = null
var frame: Rr3ActivityFrame = null
var voices: Rr3VoiceList = null
var resolution: Rr3ScoopResolution = null
var dialog: Rr3ScoopDialog = null
var award: Rr3ActivityAward = null
var demo: TlcActor = null
var _choice = NO_CHOICE
var _replay_requested = false

func enter() -> void:
	stop_sound()
	words = module.words()
	voices = Rr3VoiceList.create(self)
	resolution = Rr3ScoopResolution.create(self)
	dialog = Rr3ScoopDialog.create(self)
	board = Rr3ScoopBoard.create(self)
	frame = Rr3ActivityFrame.create(module, Rr3Assets.Activity.SCOOP)
	add_widget(frame)
	award = Rr3ActivityAward.create(self, frame, Rr3Assets.SCOOP_BOARD_BANK,
		func(sheet_key, sound_base): return board.play_sheet(sheet_key, Rr3ScoopBoard.AWARD_LAYER, sound_base))
	_load_level()
	add_options_button()
	_add_hotspots()
	start_script(_run)

func exit() -> void:
	stop_sound()
	stop_typing_song()

func start_typing_song() -> void:
	var music = module.host.use_music_player()
	if music.current_key() != Rr3Assets.SCOOP_TYPING_MUSIC:
		music.play(Rr3Assets.SCOOP_TYPING_MUSIC, true)

func stop_typing_song() -> void:
	module.host.use_music_player().stop()

func options_screen_name() -> String:
	return Rr3Session.activity_name(Rr3Assets.Activity.SCOOP)

func options_button_rect() -> Rect2i:
	return Rr3Assets.ACTIVITY_OPTIONS_BUTTON_RECT

func phrase_voice(phrase: Rr3ScoopPhrase) -> String:
	return Rr3Assets.scoop_phrase_voice(words.scoop_sound_container(rules.level), phrase.sound_id)

func show_standing_prompt() -> void:
	if rules.points == 0:
		frame.show_prompt(Rr3Assets.ACTIVITY_PROMPT_CHOOSE)
	else:
		frame.show_meter(rules.meter_count())

func on_tick() -> void:
	voices.tick()

func can_toggle_options() -> bool:
	return super() and phase == Phase.WAITING

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.LEAVING:
		return
	if spot_name == BACK_SPOT:
		_leave()
	elif phase != Phase.WAITING:
		return
	elif spot_name == OPTIONS_SPOT:
		module.open_options()
	elif spot_name == PHRASE_SPOT:
		_request_replay()
	else:
		_answer(spot_name.right(1).to_int())

func zone_at(point: Vector2i) -> String:
	if phase != Phase.DIALOG:
		return super(point)
	return BACK_SPOT if Rr3Assets.ACTIVITY_BACK_RECT.has_point(point) else ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	if phase != Phase.DIALOG:
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Rr3Assets.ACTIVITY_BACK_RECT.has_point(Vector2i(event.position)):
			_leave()
		else:
			dialog.close()
	return true

func on_key(keycode: Key) -> void:
	if phase == Phase.LEAVING:
		return
	if keycode == KEY_ESCAPE:
		_leave()
		return
	var is_enter = keycode == KEY_ENTER or keycode == KEY_KP_ENTER
	if phase == Phase.DIALOG and is_enter:
		dialog.close()
	elif phase == Phase.WAITING:
		if is_enter:
			_answer(rules.selected_desk)
		elif keycode == KEY_LEFT:
			board.highlight(rules.move_selection(-1))
		elif keycode == KEY_RIGHT:
			board.highlight(rules.move_selection(1))

func _leave() -> void:
	phase = Phase.LEAVING
	sequence.cancel()
	stop_sound()
	stop_typing_song()
	module.show_main_menu()

func _answer(desk: int) -> void:
	phase = Phase.BUSY
	rules.selected_desk = desk
	board.highlight(desk)
	_choice = desk

func _request_replay() -> void:
	if not module.session.voice_enabled():
		return
	phase = Phase.BUSY
	_replay_requested = true

func _add_hotspots() -> void:
	for ii in Rr3Assets.SCOOP_DESK_RECTS.size():
		hotspots.add_rect(DESK_SPOT_PREFIX + str(ii), Rr3Assets.SCOOP_DESK_RECTS[ii])
		hotspots.add_rect(REPORTER_SPOT_PREFIX + str(ii), Rr3Assets.SCOOP_REPORTER_RECTS[ii])
	hotspots.add_rect(PHRASE_SPOT, Rr3Assets.SCOOP_PHRASE_REGION)
	hotspots.add_rect(BACK_SPOT, Rr3Assets.ACTIVITY_BACK_RECT)

func _load_level() -> void:
	var activity = options_screen_name()
	rules = Rr3ScoopRules.create(module.level(activity), words, stage.random)
	if not module.scoop_history.is_empty():
		rules.history.assign(module.scoop_history)
	module.scoop_history = rules.history
	board.load_level(rules.level)
	frame.set_level(rules.level)
	frame.show_tokens(_stored_rounds())

func _stored_rounds() -> int:
	return module.session.round_count(module.session.active_profile, options_screen_name())

func _run() -> void:
	if not restarted and not await _run_demo():
		return
	while not Rr3ScoopRules.deadline_due(_stored_rounds()):
		if not await _run_round():
			return
		if not await _finish_round():
			return
	_start_deadline()

func _run_demo() -> bool:
	phase = Phase.BUSY
	start_typing_song()
	demo = board.play_sheet(Rr3Assets.SCOOP_DEMO, Rr3ScoopBoard.SEQUENCE_LAYER, Rr3Assets.SCOOP_DEMO_SOUND_BASE)
	if not await sequence.until_finished(demo):
		return false
	release_actor(demo)
	demo = null
	stop_sound()
	stop_typing_song()
	return true

func _run_round() -> bool:
	phase = Phase.BUSY
	if module.show_level_instruction(options_screen_name()):
		if not await sequence.until(is_top_screen):
			return false
	board.show_desks(rules.new_round(), rules.selected_desk)
	show_standing_prompt()
	while not rules.round_complete():
		if not await _run_phrase():
			return false
	return true

func _run_phrase() -> bool:
	phase = Phase.BUSY
	board.clear_poses()
	board.restart_idles()
	var phrase = rules.next_phrase()
	if phrase == null:
		return false
	var arrival = board.play_sheet(Rr3Assets.SCOOP_PHRASE_ARRIVAL, Rr3ScoopBoard.SEQUENCE_LAYER, Rr3Assets.SCOOP_ARRIVAL_SOUND_BASE)
	if not await sequence.until_finished(arrival):
		return false
	board.rest(arrival, Rr3ScoopBoard.RABBIT_POSE)
	board.show_phrase(phrase.text)
	while true:
		_choice = NO_CHOICE
		_replay_requested = false
		start_typing_song()
		phase = Phase.WAITING
		if not await sequence.until(func(): return _choice != NO_CHOICE or _replay_requested):
			return false
		if _replay_requested:
			if not await _replay(phrase):
				return false
			continue
		var desk = _choice
		var outcome = rules.choose(desk)
		if not await resolution.run(outcome, desk, phrase):
			return false
		if outcome != Rr3ScoopRules.Outcome.WRONG:
			return true
	return false

func _replay(phrase: Rr3ScoopPhrase) -> bool:
	board.highlight_phrase(true)
	if not await say_line(phrase_voice(phrase)):
		return false
	board.highlight_phrase(false)
	return true

func _finish_round() -> bool:
	phase = Phase.BUSY
	stop_typing_song()
	var session = module.session
	var activity = options_screen_name()
	var profile_name = session.active_profile
	session.set_finished(profile_name, activity, true)
	session.set_story(profile_name, activity, {"text_id": rules.pick_story()})
	var rounds = Rr3ScoopRules.complete_round(_stored_rounds())
	session.set_round_count(profile_name, activity, rounds)
	session.save()
	board.clear_poses()
	if not await award.run(rounds):
		return false
	if module.show_second_instruction(Rr3DialogRules.SecondInstruction.STORY):
		if not await sequence.until(is_top_screen):
			return false
	return true

func _start_deadline() -> void:
	phase = Phase.LEAVING
	stop_sound()
	var session = module.session
	var activity = options_screen_name()
	var profile_name = session.active_profile
	session.set_level(profile_name, activity, Rr3ScoopRules.next_level(rules.level))
	session.set_round_count(profile_name, activity, 0)
	session.save()
	module.show_scoop_deadline(rules.level)
