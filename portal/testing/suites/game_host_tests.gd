extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const WINDOW_SIZES = [Vector2i(1280, 720), Vector2i(1920, 1200), Vector2i(2560, 1600), Vector2i(800, 600)]
const GAMES_BAR = 72.0
const BASE_SIZE = Vector2(1280, 720)
const GAME_PIXEL = Vector2(400, 350)

func run(runner: Node) -> void:
	TestSupport.use_fixture_registry()
	var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID})
	runner.assert_true(host != null, "GameHost starts the fixture module")
	if host == null:
		return
	_test_viewport_setup(runner, host)
	for scaling_mode in Portal.Settings.SCALING_MODES:
		Portal.Settings.set_scaling_mode(scaling_mode)
		for window_size in WINDOW_SIZES:
			await _test_click_mapping(runner, host, window_size, scaling_mode)
	Portal.Settings.set_scaling_mode(Portal.Settings.SCALING_MODE_FIT)
	await _resize_window(runner, WINDOW_SIZES[0])
	_test_keys(runner, host)
	_test_pause_resume(runner, host)
	_test_fast_forward(runner, host)
	await _test_back_button(runner, host)
	await _test_picture_smoothing(runner)
	await _test_games_button(runner)
	await _test_hint_button(runner)
	await _test_virtual_keyboard(runner)
	await _resize_window(runner, WINDOW_SIZES[0])
	TestSupport.clear_scene()

func _test_viewport_setup(runner: Node, host: Node) -> void:
	runner.assert_true(host.stage.size == Vector2i(512, 384), "SubViewport uses the module's native size")
	runner.assert_true(host.stage.transparent_bg == false, "SubViewport is opaque")
	runner.assert_true(host.stage.snap_2d_transforms_to_pixel, "SubViewport snaps 2D transforms to pixels")
	runner.assert_true(host.viewport_container.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "game view uses nearest filtering")
	runner.assert_true(host.module.get_parent() == host.stage, "module lives under the SubViewport")
	runner.assert_true(host.game_host.save_directory == "user://games/fixture/" and DirAccess.dir_exists_absolute(host.game_host.save_directory), "save_directory is user://games/<game_id>/")

func _resize_window(runner: Node, window_size: Vector2i) -> void:
	runner.get_tree().root.size = window_size
	await TestSupport.wait_frames(runner, 3)

func _expected_window_position(window_size: Vector2i, scaling_mode: String) -> Vector2:
	var window = Vector2(window_size)
	var bar = GAMES_BAR * minf(window.x / BASE_SIZE.x, window.y / BASE_SIZE.y)
	var scale_factor = minf((window.x - bar) / 512.0, window.y / 384.0)
	if scaling_mode == Portal.Settings.SCALING_MODE_INTEGER:
		scale_factor = maxf(1.0, floorf(scale_factor))
	var offset = (window - Vector2(512, 384) * scale_factor) * 0.5
	offset.x = maxf(offset.x, bar)
	return offset + (GAME_PIXEL + Vector2(0.5, 0.5)) * scale_factor

func _test_click_mapping(runner: Node, host: Node, window_size: Vector2i, scaling_mode: String) -> void:
	await _resize_window(runner, window_size)
	host.module.received_events.clear()
	TestSupport.click_window(runner, _expected_window_position(window_size, scaling_mode))
	var clicks = host.module.received_events.filter(func(event): return event is InputEventMouseButton and event.pressed)
	var label = "click at game pixel (400, 350) maps back within 1 px at " + str(window_size.x) + "x" + str(window_size.y) + " " + scaling_mode
	if clicks.is_empty():
		runner.assert_true(false, label + " (no click arrived)")
		return
	var arrived = clicks[0].position.floor()
	runner.assert_true(absf(arrived.x - GAME_PIXEL.x) <= 1.0 and absf(arrived.y - GAME_PIXEL.y) <= 1.0, label + " (arrived " + str(clicks[0].position) + ")")
	if scaling_mode == Portal.Settings.SCALING_MODE_INTEGER:
		var pixel_scale = host.viewport_container.scale.x * host._window_pixels_per_unit()
		runner.assert_true(is_equal_approx(pixel_scale, roundf(pixel_scale)), "integer scaling uses a whole window-pixel scale at " + str(window_size.x) + "x" + str(window_size.y))

func _test_keys(runner: Node, host: Node) -> void:
	host.module.received_events.clear()
	TestSupport.press_key(runner, KEY_A)
	var key_events = host.module.received_events.filter(func(event): return event is InputEventKey)
	runner.assert_true(key_events.size() == 2 and key_events[0].physical_keycode == KEY_A and key_events[0].pressed and not key_events[1].pressed, "physical keys reach the game unchanged")
	host.module.received_events.clear()
	var fullscreen_before = Portal.Settings.fullscreen()
	TestSupport.press_key(runner, KEY_F11)
	runner.assert_true(host.module.received_events.is_empty(), "F11 does not reach the game")
	runner.assert_true(Portal.Settings.fullscreen() != fullscreen_before, "F11 toggles the persisted fullscreen setting")
	var config = ConfigFile.new()
	config.load(Portal.Settings.settings_path)
	runner.assert_true(config.get_value("display", "fullscreen") == Portal.Settings.fullscreen(), "fullscreen toggle is saved to disk")
	Portal.Settings.set_fullscreen(fullscreen_before)

func _test_pause_resume(runner: Node, host: Node) -> void:
	var clock = host.game_host.clock
	var ticks_before = host.module.tick_count
	host.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	runner.assert_true(clock.is_paused() and host.game_host.sound.is_paused(), "application pause pauses clock and sound")
	clock.advance(5.0)
	runner.assert_true(host.module.tick_count == ticks_before, "clock time does not advance while paused")
	host.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	runner.assert_true(not clock.is_paused() and not host.game_host.sound.is_paused(), "application resume resumes clock and sound")
	clock.advance(0.25)
	runner.assert_true(host.module.tick_count == ticks_before + 2, "clock ticks again after resume")
	clock.advance(10.0)
	runner.assert_true(host.module.tick_count == ticks_before + 2 + TlcClock.MAX_CATCH_UP_TICKS, "a hitch emits at most the catch-up cap")

func _runs_at(speed: float) -> bool:
	return is_equal_approx(Engine.time_scale, speed) and is_equal_approx(AudioServer.playback_speed_scale, speed) and AudioServer.is_bus_mute(0) == (speed > 1.0)

func _test_fast_forward(runner: Node, host: Node) -> void:
	var speed = host.FastForward.configured_speed()
	host.module.received_events.clear()
	runner.get_viewport().push_input(TestSupport.key_event(KEY_F10, true))
	runner.assert_true(speed > 1.0 and _runs_at(speed), "holding F10 speeds up animation and sound, and mutes")
	runner.get_viewport().push_input(TestSupport.key_event(KEY_F10, false))
	runner.assert_true(_runs_at(1.0), "letting go of F10 returns to normal speed and unmutes")
	runner.assert_true(host.module.received_events.is_empty(), "F10 does not reach the game")
	runner.get_viewport().push_input(TestSupport.key_event(KEY_F10, true))
	host.ask_to_leave()
	runner.assert_true(_runs_at(1.0), "the leave question returns to normal speed")
	host._on_leave_answered(false)
	runner.get_viewport().push_input(TestSupport.key_event(KEY_F10, true))
	host.fast_forward.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	runner.assert_true(_runs_at(1.0), "losing the window returns to normal speed")

func _test_back_button(runner: Node, host: Node) -> void:
	host.module.received_events.clear()
	Portal.handle_back()
	var key_events = host.module.received_events.filter(func(event): return event is InputEventKey)
	runner.assert_true(key_events.size() == 2 and key_events[0].keycode == KEY_ESCAPE and key_events[0].pressed, "Android back reaches the game as Escape")
	runner.assert_true(TestSupport.current_scene_script() == TestSupport.GAME_HOST_SCRIPT, "back stays in the game when the module does not allow exiting")
	host.module.exits_on_back = true
	runner.get_viewport().push_input(TestSupport.key_event(KEY_F10, true))
	Portal.handle_back()
	runner.assert_true(_runs_at(1.0), "leaving the game while holding F10 returns to normal speed")
	runner.assert_true(await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) != null, "back at a top level that allows it returns to the launcher")

func _test_picture_smoothing(runner: Node) -> void:
	var shaders = []
	for mode in Portal.Settings.PICTURE_SMOOTHING_MODES:
		Portal.Settings.set_picture_smoothing(mode)
		var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID})
		var shader_material = host.viewport_container.material if host != null else null
		shaders.append(shader_material.shader.resource_path.get_file() if shader_material != null else "")
	Portal.Settings.set_picture_smoothing(Portal.Settings.PICTURE_SMOOTHING_OFF)
	runner.assert_eq(shaders, ["", "soft_pixels.gdshader", "smooth_edges.gdshader"], "each picture smoothing choice reaches the game picture")

func _test_games_button(runner: Node) -> void:
	for window_size in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1024, 768)]:
		for scaling_mode in Portal.Settings.SCALING_MODES:
			Portal.Settings.set_scaling_mode(scaling_mode)
			var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID, "force_touch_hint": false})
			if host == null:
				runner.assert_true(false, "GameHost starts for the Games button test")
				return
			await _resize_window(runner, window_size)
			var label = " at " + str(window_size) + " " + scaling_mode
			var button_rect = host.games_button.get_global_rect()
			var screen_rect = Rect2(Vector2.ZERO, host.size)
			runner.assert_true(host.games_button.is_visible_in_tree() and screen_rect.encloses(button_rect) and not button_rect.intersects(host.game_rect), "the Games button is on screen and off the game picture" + label)
			runner.assert_true(screen_rect.grow(1.0).encloses(host.game_rect) and (window_size.x != 1024 or host.game_rect.size.x > host.size.x * 0.94), "the whole game picture fits and barely shrinks" + label)
			await _test_options_button(runner, host, label)
			await _test_show_button(runner, host, label)
			await _test_fast_button(runner, host, label)
			await _test_leave_question(runner, host, label)
	Portal.Settings.set_scaling_mode(Portal.Settings.SCALING_MODE_FIT)

func _click_control(runner: Node, control: Control) -> void:
	await TestSupport.wait_frames(runner, 2)
	TestSupport.click_window(runner, control.get_global_transform_with_canvas() * (control.size * 0.5) * runner.get_window().get_final_transform().get_scale())

func _test_options_button(runner: Node, host: Node, label: String) -> void:
	var button_rect = host.options_button.get_global_rect()
	runner.assert_true(Rect2(Vector2.ZERO, host.size).encloses(button_rect) and not button_rect.intersects(host.game_rect) and not button_rect.intersects(host.games_button.get_global_rect()), "the Options button is under the Games button and off the game picture %s%s" % [button_rect, label])
	await _click_control(runner, host.options_button)
	runner.assert_eq(host.module.options_toggles, 1, "the Options button asks the game for its options" + label)
	host.module.offers_options = false
	await _click_control(runner, host.options_button)
	runner.assert_true(host.options_button.disabled and host.module.options_toggles == 1, "the Options button is off where the game has no options" + label)
	host.module.offers_options = true

func _test_show_button(runner: Node, host: Node, label: String) -> void:
	await _click_control(runner, host.zones_button)
	var picture = host.zone_flash.texture.get_image() if host.zone_flash.visible else null
	runner.assert_true(picture != null and host.zone_flash.get_global_rect().is_equal_approx(host.game_rect) and host.zone_flash.zone_names == ["corner"], "the Show button flashes the clickable zones over the game picture" + label)
	runner.assert_true(picture != null and picture.get_pixel(12, 12).a > 0.0 and picture.get_pixel(40, 40).a == 0.0, "only the zone itself lights up" + label)
	host.zone_flash._tween.custom_step(10.0)
	runner.assert_true(not host.zone_flash.visible, "the flash ends by itself" + label)

func _test_fast_button(runner: Node, host: Node, label: String) -> void:
	var button_rect = host.fast_button.get_global_rect()
	runner.assert_true(Rect2(Vector2.ZERO, host.size).encloses(button_rect) and not button_rect.intersects(host.game_rect), "the Fast button is on screen and off the game picture" + label)
	host.fast_button.button_down.emit()
	runner.assert_true(_runs_at(host.FastForward.configured_speed()), "holding the Fast button speeds the game up" + label)
	host.fast_button.button_up.emit()
	runner.assert_true(_runs_at(1.0), "letting go of the Fast button returns to normal speed" + label)

func _test_leave_question(runner: Node, host: Node, label: String) -> void:
	host.module.received_events.clear()
	await _click_control(runner, host.games_button)
	runner.assert_true(host.is_asking_to_leave() and host.game_host.clock.is_paused() and host.game_host.sound.is_paused(), "the Games button asks first and pauses the game" + label)
	if not host.is_asking_to_leave():
		host.exit_game()
		await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
		return
	host.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	host.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	TestSupport.press_key(runner, KEY_A)
	runner.assert_true(host.game_host.clock.is_paused() and host.module.received_events.is_empty(), "the game stays paused and hears nothing during the question" + label)
	await _click_control(runner, host.leave_question.no_button)
	runner.assert_true(not host.is_asking_to_leave() and not host.game_host.clock.is_paused() and host.module.can_process(), "No goes back to the running game" + label)
	TestSupport.press_key(runner, KEY_A)
	runner.assert_true(not host.module.received_events.is_empty(), "keys reach the game again after No" + label)
	host.ask_to_leave()
	Portal.handle_back()
	runner.assert_true(not host.is_asking_to_leave() and not host.game_host.clock.is_paused(), "Android back answers No" + label)
	host.ask_to_leave()
	TestSupport.press_key(runner, KEY_ESCAPE)
	runner.assert_true(not host.is_asking_to_leave(), "Escape answers No" + label)
	host.ask_to_leave()
	await _click_control(runner, host.leave_question.yes_button)
	runner.assert_true(await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) != null, "Yes returns to the launcher" + label)

func _test_hint_button(runner: Node) -> void:
	var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID, "force_touch_hint": true})
	if host == null:
		runner.assert_true(false, "GameHost starts for the hint button test")
		return
	await _resize_window(runner, Vector2i(1280, 720))
	var button_rect = host.hint_button.get_rect()
	runner.assert_true(host.hint_button.visible, "touch hint button shows when the letterbox margin is at least 48 px")
	runner.assert_true(not button_rect.intersects(host.game_rect) and Rect2(Vector2.ZERO, host.size).encloses(button_rect), "touch hint button sits in the margin, outside the game area")
	host.module.received_events.clear()
	host.hint_button.pressed.emit()
	var key_events = host.module.received_events.filter(func(event): return event is InputEventKey)
	runner.assert_true(key_events.size() == 2 and key_events[0].keycode == KEY_F1 and key_events[0].pressed, "touch hint button sends F1 to the game")
	await _resize_window(runner, Vector2i(800, 600))
	runner.assert_true(not host.hint_button.visible, "touch hint button hides when there is no margin")
	host.exit_game()
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	var plain_host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID, "force_touch_hint": false})
	await _resize_window(runner, Vector2i(1280, 720))
	runner.assert_true(plain_host != null and not plain_host.hint_button.visible, "no hint button without a touch screen")
	if plain_host != null:
		plain_host.exit_game()
		await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)

func _test_virtual_keyboard(runner: Node) -> void:
	for touch in [true, false]:
		var host = await TestSupport.enter_game(runner, {"game_id": TestSupport.FIXTURE_GAME_ID, "force_touch_hint": touch})
		if host == null:
			runner.assert_true(false, "GameHost starts for the virtual keyboard test")
			return
		var requests: Array = []
		host.virtual_keyboard_requested.connect(func(shown): requests.append(shown))
		host.game_host.request_text_entry()
		host.game_host.set_text_entry(false)
		runner.assert_true(requests.is_empty() and not host.virtual_keyboard_shown, "no virtual keyboard request while entry is inactive, touch " + str(touch))
		host.game_host.set_text_entry(true)
		host.game_host.set_text_entry(true)
		host.game_host.request_text_entry()
		var wanted = [true, true] if touch else []
		runner.assert_true(requests == wanted and host.virtual_keyboard_shown == touch, "entry asks for the virtual keyboard only on touch devices, touch " + str(touch) + " " + str(requests))
		requests.clear()
		host.exit_game()
		runner.assert_true(requests == ([false] if touch else []) and not host.virtual_keyboard_shown, "leaving the game hides the virtual keyboard, touch " + str(touch) + " " + str(requests))
		await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
