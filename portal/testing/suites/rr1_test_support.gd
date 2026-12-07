extends "res://testing/suites/shell_test_support.gd"

const SAVE_ROOT = "user://test_rr1_shell/"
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
	extends ShellHarness

	var module: Rr1Module

	func base() -> Rr1Screen:
		return module.flow.base_screen()

	func top() -> TlcShellScreen:
		return module.flow.top_screen()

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

	func _module() -> TlcShellModule:
		return module

static func start(runner: Node, save_name: String, profile_names: Array = []) -> Harness:
	var pack = EngineTestSupport.retail_pack()
	if pack == null:
		return null
	var harness = Harness.new()
	harness.attach(runner, "rr1", pack, SAVE_ROOT + save_name + "/")
	clear_directory(harness.host.save_directory)
	if not profile_names.is_empty():
		var session = Rr1Session.load_from(harness.host.save_directory)
		for profile_name in profile_names:
			session.create_profile(profile_name)
		session.save()
	harness.module = Rr1Module.new()
	harness.start_module()
	return harness
