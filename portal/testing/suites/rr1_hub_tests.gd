extends RefCounted

const Rr1TestSupport = preload("res://testing/suites/rr1_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PORTAL_POINTS = {"match": Vector2(100, 100), "sort": Vector2(300, 100), "label": Vector2(100, 300), "train": Vector2(300, 300)}
const PORTAL_KEYS = {"match": KEY_1, "sort": KEY_2, "label": KEY_3, "train": KEY_4}
const RABBIT_POINT = Vector2(30, 100)
const RABBIT_STANDING_POSITION = Vector2i(4, 34)
const TALK_TICKS = 5
const MATCH_INTRO_SCREEN = "res://game/rr1/match/match_intro_screen.gd"
const LABEL_INTRO_SCREEN = "res://game/rr1/label/label_intro_screen.gd"
const SORT_ENTRY_SCREEN = "res://game/rr1/sort/sort_entry_screen.gd"
const TRAIN_ENTRY_SCREEN = "res://game/rr1/train/train_entry_screen.gd"
const DEMO_SCREENS = {"match": MATCH_INTRO_SCREEN, "label": LABEL_INTRO_SCREEN, "sort": SORT_ENTRY_SCREEN, "train": TRAIN_ENTRY_SCREEN}

func run(runner: Node) -> void:
	if Rr1TestSupport.EngineTestSupport.retail_pack() == null:
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_layout_and_greeting(runner)
	_test_portals(runner)
	_test_help_mat_and_escape(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the Station Hub logs no errors " + str(errors))

func _hub(runner: Node, save_name: String):
	var harness = Rr1TestSupport.start(runner, save_name, [Rr1TestSupport.PANEL_TEST_PROFILE])
	harness.module.session.set_active_profile(Rr1TestSupport.PANEL_TEST_PROFILE)
	harness.finishes_sounds = false
	harness.goto_station_hub()
	return harness

func _test_layout_and_greeting(runner: Node) -> void:
	var harness = _hub(runner, "hub_layout")
	harness.step()
	var hub = harness.base()
	var rabbit: TlcActor = hub.rabbit
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN and harness.module.stage.palette_key == Rr1Assets.HUB_PALETTE and harness.module.stage.background_key == Rr1Assets.HUB_BACKGROUND, "the hub shows palette and background 900")
	runner.assert_true(hub.actors().size() == 1 and rabbit.layer == hub.RABBIT_LAYER and rabbit.is_active(), "the hub has only the Rabbit host, on layer 10")
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.HUB_FIRST_VISIT_GREETING and hub.hub_state == hub.HubState.TALKING, "the first hub visit plays the greeting 916 on the first tick")
	harness.step(TALK_TICKS)
	var talking_cels = rabbit.drawn_cels.map(func(drawn): return drawn.cel)
	runner.assert_true(rabbit.state == TlcActor.ActorState.PLAYING and talking_cels.size() == 2 and talking_cels[0] == 1, "the Rabbit runs his talking loop during the greeting " + str(talking_cels))
	harness.click(PORTAL_POINTS["match"])
	harness.step(2)
	runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "portal clicks are ignored while the Rabbit talks")
	harness.host.sound.notify_playback_finished()
	harness.step(2)
	runner.assert_true(hub.hub_state == hub.HubState.IDLE and rabbit.drawn_cels.map(func(drawn): return drawn.position) == [RABBIT_STANDING_POSITION] and rabbit.drawn_cels[0].cel == 0, "after the greeting the Rabbit stands on cel 0 at (4,34)")
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.HUB_IDLE_LOOP, "the idle hub plays 917 when the channel is silent")
	harness.host.sound.notify_playback_finished()
	harness.step()
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.HUB_IDLE_LOOP, "917 restarts whenever it ends")
	harness.module.show_sign_in()
	harness.step()
	harness.goto_station_hub()
	runner.assert_true(harness.host.sound.current_key() != Rr1Assets.HUB_FIRST_VISIT_GREETING and harness.base().hub_state == harness.base().HubState.IDLE, "returning to the hub in the same run plays no greeting")
	harness.stop()

func _test_portals(runner: Node) -> void:
	for activity in PORTAL_POINTS:
		for input in ["click", "key"]:
			var harness = _hub(runner, "hub_portal")
			harness.module.hub_greeted = true
			harness.goto_station_hub()
			harness.step()
			if input == "click":
				harness.click(PORTAL_POINTS[activity])
			else:
				harness.press(PORTAL_KEYS[activity])
			var sounds_before = harness.host.sound.current_key()
			harness.step()
			var arrived = harness.top_script() == DEMO_SCREENS[activity] if DEMO_SCREENS.has(activity) else harness.base_script() == Rr1TestSupport.ACTIVITY_PLACEHOLDER_SCREEN and harness.base().activity == activity
			runner.assert_true(arrived and sounds_before == Rr1Assets.HUB_IDLE_LOOP and harness.host.sound.current_key() != Rr1Assets.HUB_IDLE_LOOP, "a portal " + input + " for " + activity + " stops the hub sound and enters the activity on the next tick")
			if DEMO_SCREENS.has(activity):
				harness.press(KEY_ESCAPE)
				harness.step()
			harness.press(KEY_ESCAPE)
			harness.step()
			runner.assert_true(harness.base_script() == Rr1TestSupport.STATION_HUB_SCREEN, "Escape in " + activity + " returns to the hub")
			harness.stop()

func _test_help_mat_and_escape(runner: Node) -> void:
	var harness = _hub(runner, "hub_help")
	harness.module.hub_greeted = true
	harness.goto_station_hub()
	harness.step()
	var hub = harness.base()
	harness.click(RABBIT_POINT)
	runner.assert_true(harness.host.sound.current_key() == Rr1Assets.HUB_HELP_LINE and hub.hub_state == hub.HubState.TALKING, "clicking the Rabbit plays the help line 915")
	harness.click(Rr1TestSupport.HUB_MAT_POINT)
	runner.assert_true(harness.panel() == null, "Mat is ignored while the Rabbit talks")
	harness.host.sound.notify_playback_finished()
	harness.step()
	harness.click(Rr1TestSupport.HUB_MAT_POINT)
	var panel = harness.panel()
	runner.assert_true(panel != null and panel.context == "hub", "Mat opens the Control Panel with the hub page")
	harness.step(3)
	runner.assert_true(hub.rabbit.frozen, "the hub is frozen under the Control Panel")
	harness.panel().close_panel()
	harness.step()
	runner.assert_true(harness.panel() == null and not hub.rabbit.frozen, "closing the panel resumes the hub")
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.top_script() == Rr1TestSupport.QUIT_DIALOG, "Escape on the hub opens the quit dialog")
	harness.stop()
