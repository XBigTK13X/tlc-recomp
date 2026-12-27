extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const BOOT_TICK_LIMIT = 200
const WALK_UP_TICK_LIMIT = 400
const ENTRANCE_TICK_LIMIT = 2400
const BANNER_PAUSE_TICKS = 30
const HEADLESS_BODY_CELS = [1, 2, 3, 4, 5, 6, 7, 18]
const STANDING_CEL = 0
const LINE_TICKS = 25
const TURN_BACK_TICKS = 3
const PortalTestSupport = preload("res://testing/suites/test_support.gd")
const RETAIL_REGISTRY_PATH = "res://retail/registry.json"
const WIDE_WINDOW = Vector2i(1280, 720)
const ACTIVITY_TICK_LIMIT = 3000
const HINT_TICKS = 40

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	await _test_boot_and_walk_up(runner)
	_test_walk_up_skip(runner)
	_test_entrance_dialogue(runner)
	_test_entrance_skip(runner)
	await _test_hint_button(runner)

func _test_boot_and_walk_up(runner: Node) -> void:
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	var harness = Rr1TestSupport.start(runner, "boot")
	var boot = harness.base()
	runner.assert_true(harness.base_script() == Rr1TestSupport.BOOT_SCREEN and harness.module.stage.palette_key == Rr1Assets.BOOT_PALETTE and harness.module.stage.background_key == Rr1Assets.BOOT_BACKGROUND, "the module starts on the boot screen with palette and background 500")
	var comet: TlcActor = boot.comet
	var ticks_to_hold = harness.step_until(func(): return comet.state == TlcActor.ActorState.HELD, BOOT_TICK_LIMIT)
	var banner_cels = comet.drawn_cels.map(func(drawn): return drawn.position)
	runner.assert_true(ticks_to_hold > 0 and banner_cels == [Rr1Assets.BOOT_BANNER_POSITION], "the comet plays to its hold showing the banner at (15,159) after " + str(ticks_to_hold) + " ticks " + str(banner_cels))
	harness.click(Vector2(256, 192))
	harness.press(KEY_ESCAPE)
	harness.step(BANNER_PAUSE_TICKS - 1)
	runner.assert_true(harness.base_script() == Rr1TestSupport.BOOT_SCREEN and comet.drawn_cels.map(func(drawn): return drawn.position) == [Rr1Assets.BOOT_BANNER_POSITION], "clicks and keys do not skip the boot; the banner holds for the 3 s pause")
	harness.step(2)
	runner.assert_true(harness.base_script() == Rr1TestSupport.WALK_UP_SCREEN, "the walk-up follows the banner pause")
	var walk_up = harness.base()
	runner.assert_true(harness.module.stage.palette_key == Rr1Assets.WALK_UP_PALETTE and walk_up.factory.base_position == Rr1Assets.WALK_UP_FACTORY_POSITION and walk_up.factory.layer == walk_up.FACTORY_LAYER and walk_up.factory.is_active() and not walk_up.rabbit.is_active(), "the walk-up shows the factory at (-64,-48) on layer 10 and keeps the Rabbit off stage")
	var labels = harness.module.stage.text_layer.get_children()
	runner.assert_true(labels.size() == 2 and labels[0].text == harness.module.copyright_text() and labels[0].ink == Rr1Assets.COPYRIGHT_SHADOW_INK and labels[1].ink == Rr1Assets.COPYRIGHT_TEXT_INK and labels[1].anchor_point == Rr1Assets.COPYRIGHT_TEXT_POSITION and labels[1].text != "", "the copyright line is drawn centered with its shadow")
	var rabbit: TlcActor = walk_up.rabbit
	var ticks_to_entrance = harness.step_until(func(): return harness.base_script() == Rr1TestSupport.ENTRANCE_SCREEN, WALK_UP_TICK_LIMIT)
	runner.assert_true(ticks_to_entrance > 0 and harness.sounds[0] == Rr1Assets.WALK_UP_SPEECH and harness.sounds.count(Rr1Assets.WALK_UP_SPEECH) == 1, "the walk-up plays its narration once and continues to the entrance after " + str(ticks_to_entrance) + " ticks " + str(harness.sounds))
	runner.assert_true(not is_instance_valid(rabbit), "the walk-up actors are released when the entrance starts")
	runner.assert_true(harness.screens == [Rr1TestSupport.BOOT_SCREEN, Rr1TestSupport.WALK_UP_SCREEN, Rr1TestSupport.ENTRANCE_SCREEN], "screen order is boot, walk-up, entrance " + str(harness.screens))
	harness.stop()
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the boot and walk-up log no errors " + str(errors))

func _test_walk_up_skip(runner: Node) -> void:
	for skip in ["click", "escape"]:
		var harness = Rr1TestSupport.start(runner, "walk_up_skip")
		harness.finishes_sounds = false
		harness.module.show_walk_up()
		harness.step(6)
		runner.assert_true(harness.host.sound.current_key() == Rr1Assets.WALK_UP_SPEECH, "the walk-up narration is playing")
		if skip == "click":
			harness.click(Vector2(10, 10))
		else:
			harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.base_script() == Rr1TestSupport.ENTRANCE_SCREEN and harness.host.sound.current_key() != Rr1Assets.WALK_UP_SPEECH, "a " + skip + " during the walk-up stops the narration and lands on the entrance within one tick")
		harness.stop()

func _test_entrance_dialogue(runner: Node) -> void:
	var harness = Rr1TestSupport.start(runner, "entrance")
	harness.finishes_sounds = false
	harness.module.show_entrance()
	harness.step(2)
	var entrance = harness.base()
	runner.assert_true(harness.module.stage.palette_key == Rr1Assets.ENTRANCE_PALETTE and entrance.rabbit.is_active() and entrance.rabbit.layer == entrance.RABBIT_LAYER and entrance.rabbit_head.base_position == Rr1Assets.ENTRANCE_RABBIT_TALKING_HEAD_POSITION and entrance.mat_head.base_position == Rr1Assets.ENTRANCE_MAT_TALKING_HEAD_POSITION, "the entrance shows palette 601, the Rabbit in the doorway, and places both talking heads")
	runner.assert_true(entrance.rabbit_head.is_active() and not entrance.mat.is_active() and not entrance.mat_head.is_active() and not entrance.closing_head.is_active(), "the welcome starts with only the Rabbit and his talking head")
	var sequence = entrance.sequence
	var states: Array = []
	var headless_ticks: Array = []
	var poses_during_mat: Array = []
	var line_ticks = 0
	for tick in ENTRANCE_TICK_LIMIT:
		harness.host.clock.step_ticks(1)
		if harness.base_script() == Rr1TestSupport.SIGN_IN_SCREEN:
			break
		var body_cels = entrance.rabbit.drawn_cels.map(func(drawn): return drawn.cel)
		var head_drawn = not entrance.rabbit_head.drawn_cels.is_empty() or not entrance.closing_head.drawn_cels.is_empty()
		if body_cels.any(func(cel): return HEADLESS_BODY_CELS.has(cel)) and not head_drawn:
			headless_ticks.append(tick)
		if harness.host.sound.current_key() in [Rr1Assets.ENTRANCE_DIALOGUE[6], Rr1Assets.ENTRANCE_DIALOGUE[7]]:
			poses_during_mat.append_array(body_cels)
		if not harness.host.sound.is_playing():
			continue
		var key = harness.host.sound.current_key()
		states.append([key, entrance.rabbit_head.is_active(), entrance.mat_head.is_active(), entrance.closing_head.is_active()])
		if harness.sounds.is_empty() or harness.sounds.back() != key or line_ticks == 0:
			harness.sounds.append(key)
		line_ticks += 1
		if line_ticks >= LINE_TICKS:
			line_ticks = 0
			harness.host.sound.notify_playback_finished()
	runner.assert_true(harness.sounds == Rr1Assets.ENTRANCE_DIALOGUE, "the welcome dialogue plays every line in order " + str(harness.sounds))
	runner.assert_true(headless_ticks.is_empty(), "the doorway Rabbit never shows a headless body cel without a talking head on top " + str(headless_ticks.slice(0, 5)))
	var first_standing = poses_during_mat.find(STANDING_CEL)
	var settled = poses_during_mat.slice(max(first_standing, 0))
	runner.assert_true(first_standing >= 0 and first_standing <= TURN_BACK_TICKS and settled.all(func(cel): return cel == STANDING_CEL), "the Rabbit turns back and stands facing out (cel 0) while Mat talks after landing " + str(poses_during_mat.slice(0, 6)))
	var speakers = {}
	for state in states:
		speakers[state[0]] = [state[1], state[2], state[3]]
	var dialogue = Rr1Assets.ENTRANCE_DIALOGUE
	runner.assert_true(speakers.get(dialogue[0]) == [true, false, false] and speakers.get(dialogue[3]) == [false, false, false] and speakers.get(dialogue[6]) == [false, true, false] and speakers.get(dialogue[10]) == [false, true, true], "the Rabbit head talks for the first three lines, Mat's head from the seventh, and the closing head for the last " + str(speakers))
	runner.assert_true(harness.base_script() == Rr1TestSupport.SIGN_IN_SCREEN and sequence.is_cancelled() and sequence.pending_step_count() == 0, "the entrance continues to Sign-In when the dialogue ends and leaves no sequence step running")
	harness.stop()

func _test_entrance_skip(runner: Node) -> void:
	for skip in ["click", "escape"]:
		var harness = Rr1TestSupport.start(runner, "entrance_skip")
		harness.finishes_sounds = false
		harness.module.show_entrance()
		harness.step(4)
		var sequence = harness.base().sequence
		runner.assert_true(harness.host.sound.current_key() == Rr1Assets.ENTRANCE_DIALOGUE[0], "the first welcome line is playing")
		if skip == "click":
			harness.click(Vector2(400, 350))
		else:
			harness.press(KEY_ESCAPE)
		harness.step()
		runner.assert_true(harness.base_script() == Rr1TestSupport.SIGN_IN_SCREEN and sequence.is_cancelled() and sequence.pending_step_count() == 0 and harness.host.sound.current_key() != Rr1Assets.ENTRANCE_DIALOGUE[0], "a " + skip + " during the welcome cancels it and lands on Sign-In within one tick")
		harness.stop()

func _test_hint_button(runner: Node) -> void:
	var window_size = runner.get_tree().root.size
	runner.get_tree().root.size = WIDE_WINDOW
	Portal.Registry.load_registry(RETAIL_REGISTRY_PATH)
	var host = await PortalTestSupport.enter_game(runner, {"game_id": "rr1", "force_touch_hint": true})
	if host == null:
		runner.assert_true(false, "Reader Rabbit 1 starts in the portal for the hint button")
		return
	host.game_host.clock.pause()
	await PortalTestSupport.wait_frames(runner, 3)
	var session: Rr1Session = host.module.session
	session.create_profile(Rr1TestSupport.PANEL_TEST_PROFILE)
	session.set_active_profile(Rr1TestSupport.PANEL_TEST_PROFILE)
	session.label_demo_seen = true
	session.set_sort_tutorial_pending(false)
	session.set_train_tutorial_pending(false)
	var help_lines = {"match": Rr1Assets.MATCH_LEVEL_HINTS[0], "sort": Rr1Assets.SORT_NO_CRATE_LINE, "label": Rr1Assets.LABEL_LEVEL_HINTS[0][1], "train": Rr1Assets.TRAIN_HELP_LINE}
	var silent: Array = []
	for activity in help_lines:
		host.module.show_station_hub()
		_play_host(host, func(): return host.module.flow.base_screen().get_script().resource_path == Rr1TestSupport.STATION_HUB_SCREEN, HINT_TICKS)
		host.module.show_activity(activity)
		_play_host(host, func(): return host.module.flow.overlays().is_empty() and host.module.flow.base_screen().has_method("is_accepting") and host.module.flow.base_screen().is_accepting(), ACTIVITY_TICK_LIMIT)
		PortalTestSupport.click_window(runner, host.hint_button.get_global_rect().get_center())
		if not _play_host(host, func(): return false, HINT_TICKS).has(help_lines[activity]):
			silent.append(activity)
	runner.assert_true(host.hint_button.visible and silent.is_empty(), "the tablet ? button asks for help in Match, Sort, Label, and Train, silent in " + str(silent))
	PortalTestSupport.clear_scene()
	PortalTestSupport.use_fixture_registry()
	runner.get_tree().root.size = window_size

func _play_host(host: Node, finished: Callable, limit: int) -> Array:
	var heard: Array = []
	for ii in limit:
		if finished.call():
			break
		host.game_host.clock.step_ticks(1)
		if host.game_host.sound.is_playing():
			heard.append(host.game_host.sound.current_key())
			host.game_host.sound.notify_playback_finished()
	return heard
