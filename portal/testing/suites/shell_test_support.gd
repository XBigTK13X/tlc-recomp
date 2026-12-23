extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const MAX_DRAINED_SOUNDS_PER_TICK = 20
const LETTER_COUNT = 26
const SharedPacks = preload("res://testing/suites/shared_packs.gd")

class ShellHarness:
	extends RefCounted

	var runner: Node
	var pack: TlcPack
	var viewport: SubViewport
	var host: TlcGameHost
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

	func finish_voices(kept_handles: Array = []) -> void:
		if host.sound_pool == null:
			return
		for handle in host.sound_pool.playing_handles():
			if not kept_handles.has(handle):
				host.sound_pool.stop(handle)

	func step_until(condition: Callable, limit: int) -> int:
		for ii in limit:
			if condition.call():
				return ii
			step()
		return -1 if not condition.call() else limit

	func base_script() -> String:
		var screen = _module().flow.base_screen()
		return screen.get_script().resource_path if screen != null else ""

	func top_script() -> String:
		var screen = _module().flow.top_screen()
		return screen.get_script().resource_path if screen != null else ""

	func click(point: Vector2) -> void:
		_module().flow.handle_input(EngineTestSupport.mouse_press(point))

	func press(keycode: Key) -> void:
		_module().flow.handle_input(EngineTestSupport.key_press(keycode))

	func stop() -> void:
		var game_module = _module()
		game_module.shutdown()
		host.sound.stop()
		viewport.remove_child(game_module)
		game_module.free()
		runner.remove_child(host)
		host.free()
		runner.remove_child(viewport)
		viewport.free()
		SharedPacks.release(pack)

	func attach(test_runner: Node, game_id: String, game_pack: TlcPack, save_directory: String, native_size: Vector2i = TlcStage.NATIVE_SIZE) -> void:
		runner = test_runner
		pack = game_pack
		viewport = SubViewport.new()
		viewport.size = native_size
		runner.add_child(viewport)
		host = TlcGameHost.new(game_id, pack, viewport, native_size)
		host.save_directory = save_directory

	func start_module() -> void:
		var game_module = _module()
		runner.add_child(host)
		host.clock.pause()
		game_module.name = "Module"
		viewport.add_child(game_module)
		game_module.exit_requested.connect(_on_exit_requested)
		game_module.start(host)
		game_module.flow.screen_changed.connect(_on_screen_changed)
		screens.append(base_script())

	func _module() -> TlcShellModule:
		return null

	func _on_screen_changed(screen: TlcScreen) -> void:
		screens.append(screen.get_script().resource_path)

	func _on_exit_requested() -> void:
		exit_count += 1

static func clear_directory(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	for file_name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file_name))

static func numbered_name(index: int) -> String:
	return "Player " + char(65 + index / LETTER_COUNT) + char(65 + index % LETTER_COUNT)
