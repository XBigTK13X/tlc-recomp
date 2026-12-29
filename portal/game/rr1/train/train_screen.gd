extends Rr1Screen

const TrainPlay = preload("res://game/rr1/train/train_play.gd")
const TrainTutorial = preload("res://game/rr1/train/train_tutorial.gd")

const CRATE_SPOTS = ["crate_0", "crate_1", "crate_2"]
const ENGINE_SPOT = "engine"
const RABBIT_SPOT = "rabbit"
const MAT_SPOT = "mat"
const PLAY_GAME_SPOT = "play_game"
const HELP_CHOICE = "help"
const DEMO_CHOICE = "demo"
const SKIPPABLE = ["intro", "help", "hint"]
const DEMO_KEYS = [KEY_D, KEY_E, KEY_M, KEY_O]
const EFFECT_PRIORITY = 5

var board: TrainBoard = null
var play: TrainPlay = null
var tutorial: TrainTutorial = null
var rules: TrainRules = null
var level = Rr1Session.MIN_LEVEL
var busy = false
var running = ""
var pending_choice = ""
var skip_requested = false
var skip_used = false
var tutorial_running = false
var _panel_open = false
var _panel_level = Rr1Session.MIN_LEVEL
var _demo_key_count = 0

func enter() -> void:
	show_scene(Rr1Assets.TRAIN_PALETTE, Rr1Assets.TRAIN_BACKGROUND)
	board = TrainBoard.create(self, _on_callback)
	play = TrainPlay.new()
	play.screen = self
	tutorial = TrainTutorial.new()
	tutorial.screen = self
	hotspots.add_rect(ENGINE_SPOT, Rr1Assets.TRAIN_ENGINE_RECT)
	hotspots.add_rect(RABBIT_SPOT, Rr1Assets.TRAIN_RABBIT_RECT)
	hotspots.add_rect(MAT_SPOT, Rr1Assets.TRAIN_MAT_RECT)
	for slot in CRATE_SPOTS.size():
		hotspots.add_rect(CRATE_SPOTS[slot], Rr1Assets.TRAIN_CRATE_RECTS[slot])
	level = module.train_level()
	if level != Rr1Session.MIN_LEVEL:
		module.session.set_train_tutorial_pending(false)
	if module.session.train_tutorial_pending():
		module.last_train_level = Rr1Session.MIN_LEVEL
	rules = TrainRules.create(module.last_train_level, module.train_words())
	if not start_train():
		return
	board.show_step_crates(rules.step)
	board.sync(rules)
	busy = true
	running = "entry"
	start_script(_run_entry)

func exit() -> void:
	stop_sound()
	if board != null:
		board.release()
	module.session.save()

func control_panel_context() -> String:
	return Rr1Module.TRAIN_ACTIVITY

func play_help() -> void:
	_choose(HELP_CHOICE)

func start_train() -> bool:
	rules.start_train(stage.random)
	if rules.choices != null:
		return true
	push_error("TrainScreen: there are not enough distractors for a train")
	module.show_station_hub()
	return false

func roll(count: int) -> int:
	return TrainRules.roll(count, stage.random)

func is_accepting() -> bool:
	return not busy and not _panel_open and pending_choice == ""

func set_base_spots(enabled: bool) -> void:
	for spot_name in [ENGINE_SPOT, RABBIT_SPOT, MAT_SPOT] + CRATE_SPOTS:
		hotspots.set_enabled(spot_name, enabled)

func is_silent() -> bool:
	var channel = sound_channel()
	return channel == null or not channel.is_playing()

func speak(key: String) -> void:
	stop_sound()
	start_line(key)

func effect(key: String) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.stop()
		channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func wait_silent(cuttable: bool = false) -> bool:
	return await sequence.until(func(): return is_silent() or (cuttable and skip_requested))

func rabbit_says(key: String, cuttable: bool = false) -> bool:
	board.rabbit_line()
	speak(key)
	return await wait_silent(cuttable)

func engine_says(key: String, cuttable: bool = false) -> bool:
	board.engine_line()
	speak(key)
	return await wait_silent(cuttable)

func on_tick() -> void:
	if not is_top_screen() or board == null:
		return
	if _panel_open:
		_panel_open = false
		_panel_returned()
	board.sync(rules)
	if busy or pending_choice == "":
		return
	var choice = pending_choice
	pending_choice = ""
	_dispatch(choice)

func options_spot() -> String:
	return MAT_SPOT

func on_hotspot(spot_name: String) -> void:
	if tutorial_running:
		if spot_name == PLAY_GAME_SPOT:
			skip_requested = true
		return
	_choose(spot_name)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		if _panel_open:
			return
		module.session.save()
		module.show_station_hub()
	elif keycode == KEY_F1:
		play_help()
	elif keycode == DEMO_KEYS[_demo_key_count]:
		_demo_key_count += 1
		if _demo_key_count == DEMO_KEYS.size():
			_demo_key_count = 0
			_choose(DEMO_CHOICE)
	else:
		_demo_key_count = 1 if keycode == DEMO_KEYS[0] else 0

func _choose(choice: String) -> void:
	if tutorial_running:
		return
	pending_choice = choice
	if busy and not skip_used:
		skip_used = true
		skip_requested = SKIPPABLE.has(running)

func _dispatch(choice: String) -> void:
	if CRATE_SPOTS.has(choice):
		run_choice("pick", play.pick.bind(CRATE_SPOTS.find(choice)))
	elif choice == ENGINE_SPOT:
		run_choice("engine", _run_engine_click)
	elif choice == RABBIT_SPOT:
		run_choice("rabbit", _run_rabbit)
	elif choice == MAT_SPOT:
		_open_panel()
	elif choice == HELP_CHOICE:
		run_choice("help", _run_help)
	elif choice == DEMO_CHOICE:
		run_choice("tutorial", tutorial.run)

func run_choice(name: String, body: Callable) -> void:
	busy = true
	running = name
	skip_requested = false
	skip_used = false
	await body.call()
	if sequence.is_cancelled():
		return
	busy = false
	running = ""
	skip_requested = false
	skip_used = false
	board.sync(rules)

func _run_entry() -> void:
	if level != module.last_train_level:
		await run_choice("level", run_level_instructions)
	elif module.session.train_tutorial_pending():
		await run_choice("tutorial", tutorial.run)
	else:
		await run_choice("intro", run_intro)

func run_intro() -> bool:
	running = "intro"
	board.rabbit_talks()
	board.engine_talks()
	var lines: Array = Rr1Assets.TRAIN_INTRO_LINES[roll(Rr1Assets.TRAIN_INTRO_LINES.size()) - 1]
	for key in lines:
		if skip_requested:
			break
		var said: bool
		if key == Rr1Assets.TRAIN_INTRO_ENGINE_LINE:
			board.rabbit_reset()
			said = await engine_says(key, true)
		else:
			said = await rabbit_says(key, true)
		if not said:
			return false
	skip_requested = false
	board.rabbit_done()
	board.engine_done()
	stop_sound()
	return await run_engine_word()

func run_engine_word() -> bool:
	running = "engine_word"
	if not await wait_silent():
		return false
	board.rabbit_talks()
	if not await rabbit_says(Rr1Assets.spoken_word(rules.engine_word_index())):
		return false
	board.rabbit_done()
	stop_sound()
	return true

func run_level_instructions() -> bool:
	running = "level"
	if not await wait_silent():
		return false
	board.rabbit_talks()
	level = module.train_level()
	rules.set_level(level, stage.random)
	module.last_train_level = level
	if rules.choices == null:
		push_error("TrainScreen: there are not enough distractors for a train")
		module.show_station_hub()
		return false
	if not await rabbit_says(Rr1Assets.TRAIN_LEVEL_INSTRUCTIONS[level - 1]):
		return false
	board.rabbit_done()
	board.hide_car_boxes()
	board.show_step_crates(rules.step)
	if not await wait_silent():
		return false
	board.rabbit_talks()
	if not await rabbit_says(Rr1Assets.TRAIN_HELP_LINE):
		return false
	board.rabbit_done()
	return await run_engine_word()

func _run_engine_click() -> bool:
	effect(Rr1Assets.TRAIN_ENGINE_CLICK_SOUND)
	return await wait_silent()

func _run_rabbit() -> bool:
	board.rabbit_talks()
	if not await rabbit_says(Rr1Assets.TRAIN_HELP_LINE):
		return false
	board.rabbit_done()
	return true

func _run_help() -> bool:
	board.rabbit_talks()
	if rules.choices != null:
		var flags = TrainRules.shared_letters(rules.current_word(), rules.winner_word())
		board.set_current_flags(rules.step, flags)
		board.crate_flags[rules.choices.winner_index] = flags
	if not await rabbit_says(Rr1Assets.TRAIN_HELP_LINE, true):
		return false
	skip_requested = false
	board.rabbit_done()
	stop_sound()
	board.clear_flags()
	return true

func _open_panel() -> void:
	stop_sound()
	_panel_level = level
	_panel_open = true
	module.open_control_panel(Rr1Module.TRAIN_ACTIVITY)

func _panel_returned() -> void:
	if module.train_level() == _panel_level:
		return
	if pending_choice == HELP_CHOICE:
		pending_choice = ""
	await run_choice("level", run_level_instructions)

func _on_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.TRAIN_CALLBACK_JOLT_CAR:
		board.jolt_car(event.offset_x, rules.step)
	elif code == Rr1Assets.TRAIN_CALLBACK_PLAY_SOUND:
		if event.offset_x == Rr1Assets.TRAIN_WHISTLE_CALLBACK:
			effect(Rr1Assets.TRAIN_DEPARTURE_SOUNDS[roll(Rr1Assets.TRAIN_DEPARTURE_SOUNDS.size()) - 1])
		else:
			effect(Rr1Assets.train_callback_sound(event.offset_x))
