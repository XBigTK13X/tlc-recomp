extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const SAVE_ROOT = "user://test_rr1_shell/"
const MAX_DRAINED_SOUNDS_PER_TICK = 20
const BOOT_SCREEN = "res://game/rr1/screen/boot_screen.gd"
const WALK_UP_SCREEN = "res://game/rr1/screen/walk_up_screen.gd"
const ENTRANCE_SCREEN = "res://game/rr1/screen/entrance_screen.gd"
const SIGN_IN_SCREEN = "res://game/rr1/screen/sign_in_screen.gd"
const STATION_HUB_SCREEN = "res://game/rr1/screen/station_hub_screen.gd"
const MESSAGE_DIALOG = "res://game/rr1/overlay/message_dialog.gd"
const QUIT_DIALOG = "res://game/rr1/overlay/quit_dialog.gd"
const CONTROL_PANEL = "res://game/rr1/overlay/control_panel.gd"
const ACTIVITY_PLACEHOLDER_SCREEN = "res://game/rr1/screen/activity_placeholder_screen.gd"
const HUB_MAT_POINT = Vector2(470, 190)
const PANEL_IDLE_TICK_LIMIT = 200
const PANEL_TEST_PROFILE = "Tester"

class Harness:
	extends RefCounted

	var runner: Node
	var pack: TlcPack
	var viewport: SubViewport
	var host: TlcGameHost
	var module: Rr1Module
	var sounds: Array = []
	var screens: Array = []
	var finishes_sounds = true
	var exit_count = 0

	func step(count: int = 1) -> void:
		for ii in count:
			host.clock.step_ticks(1)
			if finishes_sounds:
				drain_sounds()

	func drain_sounds() -> void:
		for ii in MAX_DRAINED_SOUNDS_PER_TICK:
			if not host.sound.is_playing():
				return
			sounds.append(host.sound.current_key())
			host.sound.notify_playback_finished()

	func step_until(condition: Callable, limit: int) -> int:
		for ii in limit:
			if condition.call():
				return ii
			step()
		return -1 if not condition.call() else limit

	func base_script() -> String:
		var screen = module.flow.base_screen()
		return screen.get_script().resource_path if screen != null else ""

	func top_script() -> String:
		var screen = module.flow.top_screen()
		return screen.get_script().resource_path if screen != null else ""

	func base() -> Rr1Screen:
		return module.flow.base_screen()

	func top() -> Rr1Screen:
		return module.flow.top_screen()

	func click(point: Vector2) -> void:
		module.flow.handle_input(EngineTestSupport.mouse_press(point))

	func press(keycode: Key) -> void:
		module.flow.handle_input(EngineTestSupport.key_press(keycode))

	func goto_sign_in() -> void:
		module.show_sign_in()
		step()

	func goto_station_hub() -> void:
		module.show_station_hub()
		step()

	func goto_activity(activity: String) -> void:
		module.show_activity(activity)
		step()

	func settle_hub() -> bool:
		return step_until(func(): return base().hub_state == base().HubState.IDLE and not base().sound_channel().is_playing_key(Rr1Assets.HUB_FIRST_VISIT_GREETING), PANEL_IDLE_TICK_LIMIT) >= 0

	func panel():
		var screen = module.flow.top_screen()
		return screen if screen != null and screen.get_script().resource_path == CONTROL_PANEL else null

	func wait_panel_idle() -> bool:
		return step_until(func(): return panel() != null and panel().is_idle(), PANEL_IDLE_TICK_LIMIT) >= 0

	func panel_button(sheet_key: String):
		var page = panel().current_page()
		return page.button_with_sheet(sheet_key) if page != null else null

	func panel_button_center(sheet_key: String) -> Vector2:
		var button = panel_button(sheet_key)
		return Vector2(panel()._first_cel_rect(button.actor).get_center())

	func click_panel_button(sheet_key: String) -> void:
		click(panel_button_center(sheet_key))

	func stop() -> void:
		module.shutdown()
		host.sound.stop()
		viewport.remove_child(module)
		module.free()
		runner.remove_child(host)
		host.free()
		runner.remove_child(viewport)
		viewport.free()
		pack.close()

	func _on_screen_changed(screen: TlcScreen) -> void:
		screens.append(screen.get_script().resource_path)

	func _on_exit_requested() -> void:
		exit_count += 1

static func start(runner: Node, save_name: String, profile_names: Array = []) -> Harness:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return null
	var harness = Harness.new()
	harness.runner = runner
	harness.pack = pack
	harness.viewport = SubViewport.new()
	harness.viewport.size = TlcStage.NATIVE_SIZE
	runner.add_child(harness.viewport)
	harness.host = TlcGameHost.new("rr1", pack, harness.viewport, TlcStage.NATIVE_SIZE)
	harness.host.save_directory = SAVE_ROOT + save_name + "/"
	clear_directory(harness.host.save_directory)
	if not profile_names.is_empty():
		var session = Rr1Session.load_from(harness.host.save_directory)
		for profile_name in profile_names:
			session.create_profile(profile_name)
		session.save()
	runner.add_child(harness.host)
	harness.host.clock.pause()
	harness.module = Rr1Module.new()
	harness.module.name = "Module"
	harness.viewport.add_child(harness.module)
	harness.module.exit_requested.connect(harness._on_exit_requested)
	harness.module.start(harness.host)
	harness.module.flow.screen_changed.connect(harness._on_screen_changed)
	harness.screens.append(harness.base_script())
	return harness

static func clear_directory(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	for file_name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file_name))

static func numbered_name(index: int) -> String:
	return "Player " + char(65 + index / 26) + char(65 + index % 26)
