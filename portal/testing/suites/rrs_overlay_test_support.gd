extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const PACK_PATH = "res://retail/rrs.tlczip"
const PLAYER = "Overlay Tester"
const SEED = 7

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrsModule
	var save_directory = ""

	func _module() -> TlcShellModule:
		return module

	func session() -> RrsSession:
		return module.session

	func base() -> RrsScreen:
		return module.flow.base_screen() as RrsScreen

	func top() -> RrsScreen:
		return module.flow.top_screen() as RrsScreen

	func top_name() -> String:
		var screen = module.flow.top_screen()
		if screen is RrsTransitionScreen:
			return "transition"
		if screen is RrsQuitQuestion:
			return "quit_question"
		if screen is RrsBezel:
			return "bezel"
		if screen is RrsOptions:
			return "options"
		if screen is RrsWorldScreen:
			return "world"
		if screen is RrsRoomScreen:
			return module.current_route.name
		if screen is RrsProgressScreen:
			return "progress"
		if screen is RrsMovieScreen:
			return module.current_route.name
		if screen is RrsMirrorScreen:
			return "mirror"
		if screen is RrsRunwayScreen:
			return "runway"
		if screen is RrsScienceScreen:
			return "science"
		if screen is RrsJournalScreen:
			return "journal"
		if screen is RrsEmailScreen:
			return "email"
		return "sign_in" if screen is RrsSignInScreen else ""

	func advance(milliseconds: int, times: int = 1) -> void:
		for ii in times:
			host.clock.advanced.emit(milliseconds)

	func playing(sound_key: String) -> bool:
		return module.sound_handles.has(sound_key) and host.sound_pool.is_active(module.sound_handles[sound_key])

	func point_on(actor: TlcActor) -> Vector2i:
		var drawn: Dictionary = actor.drawn_cels.back()
		var size = actor.sheet.cel_size(actor.current_track()[actor.event_index].code)
		for row in size.y:
			for column in size.x:
				var point = Vector2i(drawn.position) + Vector2i(column, size.y / 2 + (row + 1) / 2 * (1 if row % 2 == 0 else -1))
				if actor.is_opaque_at(point):
					return point
		return Vector2i(-1, -1)

	func key(keycode: Key, control: bool = false) -> void:
		var event = EngineTestSupport.key_press(keycode)
		event.ctrl_pressed = control
		module.flow.handle_input(event)
		step(2)

	func click_at(point: Vector2i) -> void:
		click(Vector2(point))
		step(2)

	func back() -> void:
		module.handle_back()
		step(2)

	func enter_screen(screen_name: String, fields: Dictionary = {}) -> void:
		for player_name in session().profile_names():
			session().delete_profile(player_name)
		session().add_player(PLAYER)
		session().world_opened()
		session().music_enabled = true
		session().first_visit_heard = false
		session().record().merge(fields, true)
		module.replace_screen(screen_name)
		step(2)

static func open(runner: Node, save_directory: String) -> Harness:
	ShellTestSupport.clear_directory(save_directory)
	var harness = Harness.new()
	harness.save_directory = save_directory
	harness.attach(runner, "rrs", ShellTestSupport.SharedPacks.open_path(PACK_PATH), save_directory, RrsAssets.NATIVE_SIZE)
	harness.module = RrsModule.new()
	harness.start_module()
	harness.session().random.seed = SEED
	return harness

static func close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(harness.save_directory)
