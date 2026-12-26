extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_engine_shell/"
const WIDE_SIZE = Vector2i(640, 480)
const PLACED_TRACKS = [[[0, 0, 0], [40, 30, 1], [90, 60, 1], [0, 0, -1]]]
const BUTTON_TRACKS = [[[0, 0, 0], [0, 0, -4], [0, 0, 1], [0, 0, -4]]]

class WideHarness:
	extends ShellTestSupport.ShellHarness

	var module: SavingModule

	func _module() -> TlcShellModule:
		return module

class SpeechChannel:
	extends RefCounted

	var current = ""
	var played: Array = []

	func play(key: String, _priority: int, _category: int = 0) -> bool:
		current = key
		played.append(key)
		return true

	func is_playing() -> bool:
		return current != ""

	func is_playing_key(key: String) -> bool:
		return current == key

	func stop() -> void:
		current = ""

class MessageScreen:
	extends TlcMessageDialog

	func create_actor(sheet_key: String, layer: int) -> TlcActor:
		return EngineTestSupport.synthetic_screen_actor(self, BUTTON_TRACKS, sheet_key, layer)

class QuitScreen:
	extends TlcQuitDialog

	func create_actor(sheet_key: String, layer: int) -> TlcActor:
		return EngineTestSupport.synthetic_screen_actor(self, BUTTON_TRACKS, sheet_key, layer)

class ShapedQuitScreen:
	extends QuitScreen

	func _add_button_spots() -> void:
		hotspots.add_predicate(YES_SPOT, Rect2i(0, 0, 10, 10), func(point): return point.x > 4)
		hotspots.add_predicate(NO_SPOT, Rect2i(20, 0, 10, 10), func(_point): return true)

class PanelScreen:
	extends TlcControlPanel

	var pressed: Array = []
	var close_requests: Array = []

	func create_actor(sheet_key: String, layer: int) -> TlcActor:
		return EngineTestSupport.synthetic_screen_actor(self, BUTTON_TRACKS, sheet_key, layer)

	func _main_page() -> TlcControlPanelPage:
		var page = TlcControlPanelPage.new()
		var button = page.add_button("button", Vector2i(20, 20), "button name")
		button.action = func(source): pressed.append(source.sheet_key)
		return page

	func _request_close(after: Callable) -> void:
		close_requests.append(after)

class KeyEventScreen:
	extends TlcScreen

	var consumes = false
	var events: Array = []
	var keys: Array = []

	func on_key_event(event: InputEventKey) -> bool:
		events.append([event.keycode, event.ctrl_pressed, event.echo])
		return consumes

	func on_key(keycode: Key) -> void:
		keys.append(keycode)

class SyntheticStore:
	extends TlcProfileStore

	var setting = 0

	func _settings() -> Dictionary:
		return {"setting": setting}

	func _apply_settings(stored: Dictionary) -> void:
		setting = int(stored.get("setting", 0))

class FreeTextRoster:
	extends TlcSignInRoster

	func _accepts(character: String) -> bool:
		return is_letter(character) if typed == "" else character.length() == 1

	func _sort_key(profile_name: String) -> String:
		return profile_name.to_lower()

	func _cased(character: String) -> String:
		return character.to_upper() if typed == "" else character

class SavingModule:
	extends TlcShellModule

	var save_count = 0
	var changes = 0

	func start(game_host: TlcGameHost) -> void:
		start_shell(game_host)

	func change() -> void:
		_request(func(): changes += 1)

	func _save_state() -> void:
		save_count += 1

func run(runner: Node) -> void:
	_test_profile_store(runner)
	_test_roster(runner)
	_test_roster_rows(runner)
	_test_roster_rules(runner)
	_test_roster_view(runner)
	_test_key_letters(runner)
	_test_key_events(runner)
	await _test_message_dialog(runner)
	await _test_quit_dialog(runner)
	_test_shaped_quit_dialog(runner)
	await _test_control_panel(runner)
	_test_module(runner)
	_test_frame_hotspots(runner)
	_test_harness(runner)

func _store() -> SyntheticStore:
	var store = SyntheticStore.new()
	store.load_directory(SAVE_DIRECTORY)
	return store

func _test_profile_store(runner: Node) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var store = _store()
	runner.assert_true(not store.create_profile(" Amy") and not store.create_profile("") and not store.create_profile("a".repeat(TlcProfileStore.MAX_NAME_LENGTH + 1)), "the profile store rejects invalid names")
	for ii in TlcProfileStore.MAX_PROFILES:
		store.create_profile(ShellTestSupport.numbered_name(ii))
	runner.assert_true(store.is_full() and not store.create_profile("Extra"), "the profile store caps the roster")
	store.set_active_profile(ShellTestSupport.numbered_name(0))
	store.setting = 7
	store.save()
	var reloaded = _store()
	runner.assert_true(reloaded.profile_count() == TlcProfileStore.MAX_PROFILES and reloaded.active_profile == store.active_profile and reloaded.setting == 7, "the profile store round-trips profiles and game settings")
	reloaded.delete_profile(reloaded.active_profile)
	runner.assert_true(reloaded.active_profile == "", "deleting the active profile clears it")
	var file = FileAccess.open(store.save_path, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	var recovered = _store()
	runner.assert_true(recovered.recovered_from_corrupt_file and recovered.profile_count() == 0 and FileAccess.file_exists(store.save_path + TlcProfileStore.CORRUPT_SUFFIX), "the profile store recovers from a corrupt file and keeps a copy")

func _test_roster(runner: Node) -> void:
	var roster = TlcSignInRoster.create(["Bob", "Amy"])
	roster.type_character("c")
	runner.assert_true(roster.pending_name() == "C" and roster.visible_names() == ["Amy", "Bob", "C"], "the shared roster inserts a typed name in order")
	roster.delete_letter()
	runner.assert_true(not roster.has_pending() and roster.count() == 2, "the shared roster removes an erased pending name")

func _test_roster_rows(runner: Node) -> void:
	var roster = TlcSignInRoster.new()
	roster.visible_rows = 5
	roster.load_names(["Fay", "Eve", "Dan", "Cat", "Bob", "Amy"])
	for ii in 4:
		roster.scroll_down()
	runner.assert_true(roster.visible_names() == ["Amy", "Bob", "Cat", "Dan", "Eve"] and roster.top == 0, "the shared roster shows the requested row count")
	roster.scroll_down()
	runner.assert_true(roster.top == 1 and roster.highlighted_row() == 4, "the shared roster scrolls past the requested row count")
	runner.assert_true(roster.select_row(0) and roster.selected_name() == "Bob" and not roster.select_row(5), "the shared roster selects only shown rows")

func _test_roster_rules(runner: Node) -> void:
	var roster = FreeTextRoster.new()
	roster.load_names(["bea", "Cal", "Abe"])
	runner.assert_true(roster.names == ["Abe", "bea", "Cal"], "a roster sort key orders names without regard to case")
	roster.type_character("b")
	runner.assert_true(not roster.has_pending() and roster.selected_name() == "bea", "a roster sort key matches prefixes without regard to case")
	runner.assert_true(roster.type_character("7") == TlcSignInRoster.TypeResult.ACCEPTED and roster.pending_name() == "B7" and roster.names == ["Abe", "B7", "bea", "Cal"], "a roster character rule admits more characters and inserts by sort key")

func _test_roster_view(runner: Node) -> void:
	var style = TlcRosterView.Style.new()
	style.bar = Rect2i(10, 20, 30, 8)
	style.text_origin = Vector2i(12, 27)
	style.row_stride = 10
	style.row_ink = 1
	style.typed_ink = 2
	style.completion_ink = 3
	var view = TlcRosterView.create(EngineTextTests.synthetic_font(), style)
	var roster = TlcSignInRoster.create(["Amy", "Cat"])
	roster.type_character("c")
	view.show_roster(roster)
	runner.assert_true(view.label_texts() == [["Amy", 1], ["C", 2], ["at", 3]], "the roster view inks plain, typed, and completion text")
	runner.assert_true(view.bar.visible and view.bar.position == Vector2(10, 30) and view.bar.scale == Vector2(30, 8), "the roster view places the highlight bar on the selected row")
	view.free()

func _test_key_letters(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	var key = EngineTestSupport.synthetic_actor(stage, BUTTON_TRACKS)
	key.show_still(0)
	var letters = TlcKeyLetters.new()
	letters.font = EngineTextTests.synthetic_font()
	letters.baseline_rise = 1
	letters.pressed_cel = 1
	letters.pressed_offset = 2
	var label = letters.add_key(key, "A")
	var resting = label.anchor_point
	key.resume()
	for ii in 3:
		key.step()
	letters.update()
	runner.assert_true(label.anchor_point == resting + Vector2i(2, 2), "key letters follow the pressed cel")
	stage.free()

func _flow(runner: Node) -> Dictionary:
	var clock = TlcClock.new()
	var stage = EngineTestSupport.synthetic_stage()
	var channel = SpeechChannel.new()
	stage.sound_channel = channel
	stage.attach_clock(clock)
	var flow = TlcScreenFlow.create(stage, clock)
	runner.add_child(clock)
	runner.add_child(stage)
	stage.add_child(flow)
	clock.pause()
	return {"flow": flow, "stage": stage, "clock": clock, "channel": channel}

func _free_flow(runner: Node, parts: Dictionary) -> void:
	parts.flow.close_all()
	parts.stage.detach_clock()
	for part in [parts.stage, parts.clock]:
		runner.remove_child(part)
		part.free()

func _test_key_events(runner: Node) -> void:
	var parts = _flow(runner)
	var screen = KeyEventScreen.new()
	parts.flow.goto(screen)
	var event = EngineTestSupport.key_press(KEY_R)
	event.ctrl_pressed = true
	parts.flow.handle_input(event)
	screen.consumes = true
	event.echo = true
	parts.flow.handle_input(event)
	runner.assert_true(screen.events == [[KEY_R, true, false], [KEY_R, true, true]] and screen.keys == [KEY_R], "a screen sees modifiers and repeats, and may consume a key")
	_free_flow(runner, parts)

func _test_message_dialog(runner: Node) -> void:
	var parts = _flow(runner)
	var dialog = MessageScreen.new()
	dialog.has_cancel = true
	var events: Array = []
	dialog.answered.connect(func(accepted): events.append(accepted))
	dialog.close_requested.connect(func(): events.append("close"))
	parts.flow.push_overlay(dialog)
	dialog.on_hotspot(TlcMessageDialog.CANCEL_SPOT)
	dialog.on_hotspot(TlcMessageDialog.OK_SPOT)
	runner.assert_true(events == [false, "close"], "the message dialog answers once and then asks to close")
	_free_flow(runner, parts)

func _quit_dialog(parts: Dictionary, events: Array) -> QuitScreen:
	var dialog = QuitScreen.new()
	dialog.question_line = "question"
	dialog.goodbye_line = "goodbye"
	dialog.close_requested.connect(func(): events.append("close"))
	dialog.leave_requested.connect(func(): events.append("leave"))
	parts.flow.push_overlay(dialog)
	return dialog

func _test_quit_dialog(runner: Node) -> void:
	var parts = _flow(runner)
	var events: Array = []
	var declined = _quit_dialog(parts, events)
	declined.on_hotspot(TlcQuitDialog.NO_SPOT)
	runner.assert_true(events == ["close"] and parts.channel.played == ["question"] and not parts.channel.is_playing(), "declining stops the question and closes at once")
	parts.flow.pop_overlay()
	events.clear()
	var accepted = _quit_dialog(parts, events)
	accepted.on_hotspot(TlcQuitDialog.YES_SPOT)
	parts.clock.step_ticks(1)
	runner.assert_true(events.is_empty() and parts.channel.current == "goodbye", "accepting waits for the goodbye line")
	parts.channel.stop()
	parts.clock.step_ticks(1)
	runner.assert_true(events == ["leave"], "the goodbye line ends in a leave request")
	parts.flow.pop_overlay()
	events.clear()
	var keyed = _quit_dialog(parts, events)
	keyed.goodbye_line = ""
	keyed.yes_track = 0
	keyed.no_track = 0
	keyed.yes_keys = [KEY_Y]
	keyed.no_keys = [KEY_N]
	keyed.on_key(KEY_ENTER)
	runner.assert_true(events.is_empty(), "keys outside the key map do nothing")
	keyed.on_key(KEY_Y)
	parts.clock.step_ticks(1)
	runner.assert_true(events == ["leave"] and keyed.yes_button.state != TlcActor.ActorState.HELD, "a mapped yes key leaves at once when there is no goodbye line")
	parts.flow.pop_overlay()
	events.clear()
	var refused = _quit_dialog(parts, events)
	refused.no_keys = [KEY_N]
	refused.on_key(KEY_N)
	runner.assert_true(events == ["close"], "a mapped no key declines")
	_free_flow(runner, parts)

func _test_shaped_quit_dialog(runner: Node) -> void:
	var parts = _flow(runner)
	var events: Array = []
	var dialog = ShapedQuitScreen.new()
	dialog.question_line = "question"
	dialog.close_requested.connect(func(): events.append("close"))
	dialog.leave_requested.connect(func(): events.append("leave"))
	parts.flow.push_overlay(dialog)
	runner.assert_true(dialog.question == null and dialog.box != null and dialog.actors().size() == 3 and parts.channel.current == "question", "a quit dialog without a question picture still asks")
	parts.flow.handle_input(EngineTestSupport.mouse_press(Vector2(2, 2)))
	runner.assert_true(events.is_empty(), "a press beside a shaped quit button does nothing")
	parts.flow.handle_input(EngineTestSupport.mouse_press(Vector2(6, 2)))
	runner.assert_true(events == ["leave"], "a press on a shaped quit button answers")
	_free_flow(runner, parts)

func _test_control_panel(runner: Node) -> void:
	var parts = _flow(runner)
	var panel = PanelScreen.new()
	parts.flow.push_overlay(panel)
	panel.on_hotspot(TlcControlPanel.BUTTON_SPOT_PREFIX + "0")
	parts.clock.step_ticks(3)
	runner.assert_true(not panel.is_idle() and panel.pressed.is_empty() and parts.channel.current == "button name", "a pressed button waits for its spoken name")
	parts.channel.stop()
	parts.clock.step_ticks(1)
	runner.assert_true(panel.is_idle() and panel.pressed == ["button"], "a held button with silence runs its action")
	panel.open_page(TlcControlPanelPage.new())
	runner.assert_true(panel.pages.size() == 2 and panel.pages[0].buttons[0].actor == null, "opening a page tears down the page below")
	panel.close_page()
	runner.assert_true(panel.pages.size() == 1 and panel.pages[0].buttons[0].actor != null, "closing a page rebuilds the page below")
	panel.on_hotspot(TlcControlPanel.CLOSE_SPOT)
	panel.on_hotspot(TlcControlPanel.EARS_SPOT)
	runner.assert_true(panel.close_requests.size() == 1 and not panel.is_idle(), "the panel asks to close only once")
	_free_flow(runner, parts)

func _test_module(runner: Node) -> void:
	var viewport = SubViewport.new()
	runner.add_child(viewport)
	var host = TlcGameHost.new("engine_shell_test", null, viewport, TlcStage.NATIVE_SIZE)
	runner.add_child(host)
	host.clock.pause()
	var module = SavingModule.new()
	viewport.add_child(module)
	var exits: Array = []
	module.exit_requested.connect(func(): exits.append(true))
	module.start(host)
	module.change()
	runner.assert_true(module.changes == 0 and module.has_pending_change(), "a screen change waits for the next tick")
	host.clock.step_ticks(1)
	runner.assert_true(module.changes == 1 and not module.has_pending_change(), "the pending change runs once")
	module.leave_game()
	host.clock.step_ticks(1)
	runner.assert_true(exits.size() == 1 and module.save_count == 1, "leaving saves and then requests the exit")
	module.shutdown()
	module.shutdown()
	module.change()
	runner.assert_true(module.save_count == 2 and not module.has_pending_change(), "shutdown saves once and refuses later changes")
	viewport.remove_child(module)
	module.free()
	runner.remove_child(host)
	host.free()
	runner.remove_child(viewport)
	viewport.free()

func _test_frame_hotspots(runner: Node) -> void:
	var stage = EngineTestSupport.synthetic_stage()
	var screen = TlcShellScreen.new()
	screen.stage = stage
	screen.hotspots = TlcHotspotLayer.new()
	var actor = EngineTestSupport.synthetic_screen_actor(screen, PLACED_TRACKS, "buttons", 1)
	actor.set_base_position(Vector2i(5, 7))
	screen.add_hotspot_for_actor_frame("first", actor, 0, 1)
	screen.add_hotspot_for_actor_frame("second", actor, 0, 2)
	screen.add_hotspot_for_actor_frame("missing", actor, 0, 3)
	var cel_size = actor.sheet.cel_size(1)
	runner.assert_true(screen.hotspots.spot_rect("first") == Rect2i(Vector2i(45, 37), cel_size) and screen.hotspots.spot_rect("second") == Rect2i(Vector2i(95, 67), cel_size), "a frame hotspot covers its frame where the sheet places it")
	runner.assert_true(not screen.hotspots.has_spot("missing"), "a frame past the end of a track adds no hotspot")
	screen.release_owned_nodes()
	screen.free()
	stage.free()

func _test_harness(runner: Node) -> void:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = WideHarness.new()
	harness.attach(runner, "engine_shell_test", null, SAVE_DIRECTORY, WIDE_SIZE)
	harness.module = SavingModule.new()
	harness.module.start_shell(harness.host)
	runner.assert_true(harness.module.stage.native_size == WIDE_SIZE and harness.viewport.size == WIDE_SIZE, "the shell harness runs a module at the requested size")
	harness.finish_voices()
	runner.assert_true(harness.host.sound_pool == null, "finishing voices makes no sound pool")
	var pool = harness.host.use_sound_pool()
	runner.add_child(harness.host)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.data = PackedByteArray([0, 0, 0, 0])
	var voice = pool.play_stream("voice", stream)
	var song = pool.play_stream("song", stream, TlcSoundChannel.Category.EFFECT, 0.0, true)
	harness.finish_voices([song])
	runner.assert_true(not pool.is_active(voice) and pool.is_active(song), "finishing voices ends the clips and keeps the named handles")
	harness.finish_voices()
	runner.assert_true(pool.is_idle(), "finishing voices ends every clip when none is kept")
	harness.module.shutdown()
	harness.module.free()
	runner.remove_child(harness.host)
	harness.host.free()
	runner.remove_child(harness.viewport)
	harness.viewport.free()
