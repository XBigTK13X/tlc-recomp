extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const Rr2ExitRoutes = preload("res://testing/suites/rr2_exit_routes.gd")
const Rr3ExitRoutes = preload("res://testing/suites/rr3_exit_routes.gd")
const RrkExitRouteStates = preload("res://testing/suites/rrk_exit_route_states.gd")
const RrfExitRouteStates = preload("res://testing/suites/rrf_exit_route_states.gd")

const RrsExitRouteStates = preload("res://testing/suites/rrs_exit_route_states.gd")

const ROUND_COUNT = 10
const SETTLE_FRAMES = 5
const MID_SEQUENCE_TICKS = 12
const MEMORY_GROWTH_LIMIT_BYTES = 5 * 1024 * 1024
const PROFILE_NAME = "Stress"
const GAME_SCRIPT_ROOT = "res://game/"
const RR1_GAME_ID = "rr1"
const RR2_GAME_ID = "rr2"
const RR3_GAME_ID = "rr3"
const RRK_GAME_ID = "rrk"
const RRF_GAME_ID = "rrf"
const RRS_GAME_ID = "rrs"
const GAME_IDS = [RR1_GAME_ID, RR2_GAME_ID, RR3_GAME_ID, RRK_GAME_ID, RRF_GAME_ID, RRS_GAME_ID]
const RR1_PANEL_STATE = "_panel"
const RR1_STATES = ["hub", "match", "label", "sort", "train", "hub_panel", "match_panel", "label_panel", "sort_panel", "train_panel"]
const RR2_STATES = [
	"word_mine_praise",
	"vowel_pond_help",
	"match_help",
	"dance_help",
	"word_mine_panel",
	"vowel_pond_panel",
	"match_panel",
	"dance_panel",
	"word_mine_level_finished",
	"vowel_pond_level_finished",
]
const RR3_STATES = [
	"sign_in_typing",
	"ed_typing",
	"clue_reading",
	"press_printing",
	"help_over_peek_waiting",
	"scoop_award",
	"main_menu",
	"options_activity",
	"peek_cartoon",
	"help_over_press_board",
]
const STATES = {RR1_GAME_ID: RR1_STATES, RR2_GAME_ID: RR2_STATES, RR3_GAME_ID: RR3_STATES, RRK_GAME_ID: RrkExitRouteStates.STATES, RRF_GAME_ID: RrfExitRouteStates.STATES, RRS_GAME_ID: RrsExitRouteStates.STATES}

var _problems: Array = []
var _visit_count = 0
var _listener_count = 0
var _palette_count = 0
var _sounding_count = 0
var _music_count = 0
var _keyboard_count = 0
var _keyboard_shown = false

func run(runner: Node) -> void:
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
	await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	await _play_round(runner, 0)
	var baseline_nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var baseline_orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var baseline_memory = Performance.get_monitor(Performance.MEMORY_STATIC)
	_visit_count = 0
	_listener_count = 0
	_palette_count = 0
	_sounding_count = 0
	_music_count = 0
	_keyboard_count = 0
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	for round_index in ROUND_COUNT:
		await _play_round(runner, round_index)
	OS.remove_logger(counter)
	var nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var memory_growth = Performance.get_monitor(Performance.MEMORY_STATIC) - baseline_memory
	runner.assert_true(_visit_count == ROUND_COUNT * GAME_IDS.size(), "back to back: RR1, RR2, RR3, RRK, RRF, and RRS are each entered and left in each of " + str(ROUND_COUNT) + " rounds (" + str(_visit_count) + " visits)")
	runner.assert_true(_listener_count > 0 and _palette_count > 0 and _sounding_count > 0, "back to back: the exits happen with clock listeners, palettes, and sounds live (" + str(_listener_count) + ", " + str(_palette_count) + ", " + str(_sounding_count) + ")")
	runner.assert_true(_music_count > 0 and _keyboard_count > 0, "back to back: the exits happen with music playing and the virtual keyboard shown (" + str(_music_count) + ", " + str(_keyboard_count) + ")")
	runner.assert_true(_problems.is_empty(), "back to back: no game leaves nodes, sounds, music players, palettes, clock listeners, or the virtual keyboard behind " + str(_problems.slice(0, 5)))
	runner.assert_true(nodes == baseline_nodes, "back to back: node count returns to baseline (" + str(nodes) + " vs " + str(baseline_nodes) + ")")
	runner.assert_true(orphans == baseline_orphans, "back to back: orphan node count returns to baseline (" + str(orphans) + " vs " + str(baseline_orphans) + ")")
	runner.assert_true(memory_growth < MEMORY_GROWTH_LIMIT_BYTES, "back to back: memory growth over " + str(ROUND_COUNT) + " rounds is under 5 MB (" + str(int(memory_growth / 1024)) + " KB)")
	runner.assert_true(counter.error_count == 0, "back to back: no errors logged (" + str(counter.error_count) + ") " + str(counter.messages.slice(0, 3)))

func _play_round(runner: Node, round_index: int) -> void:
	for game_id in GAME_IDS:
		await _visit(runner, game_id, STATES[game_id][round_index % STATES[game_id].size()])

func _visit(runner: Node, game_id: String, state: String) -> void:
	var label = game_id + " " + state
	var host = await TestSupport.enter_game(runner, {"game_id": game_id, "force_touch_hint": true})
	if host == null:
		_problems.append(label + ": did not start")
		return
	if _keyboard_shown or host.virtual_keyboard_shown or host.game_host.text_entry_active:
		_problems.append(label + ": started with the virtual keyboard shown")
	host.virtual_keyboard_requested.connect(_on_keyboard_requested)
	if not _enter_state(host, game_id, state):
		_problems.append(label + ": state not reached")
	var leftovers = _watch(host, game_id, label)
	if _keyboard_shown:
		_keyboard_count += 1
	_leave(host, label)
	host = null
	if await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) == null:
		_problems.append(label + ": did not return to the launcher")
		return
	await TestSupport.wait_frames(runner, SETTLE_FRAMES)
	for description in leftovers:
		if leftovers[description].get_ref() != null:
			_problems.append(label + ": " + description + " survived")
	for player in runner.get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if player.playing:
			_problems.append(label + ": " + str(player.get_path()) + " is still playing")
	if _keyboard_shown:
		_problems.append(label + ": virtual keyboard still shown after exit")
	_visit_count += 1

func _on_keyboard_requested(shown: bool) -> void:
	_keyboard_shown = shown

func _enter_state(host: Node, game_id: String, state: String) -> bool:
	match game_id:
		RR1_GAME_ID:
			return _enter_rr1_state(host, state)
		RR2_GAME_ID:
			return _enter_rr2_state(host, state)
		RR3_GAME_ID:
			return _enter_rr3_state(host, state)
		RRF_GAME_ID:
			return RrfExitRouteStates.new().prepare_state(host, state)
		RRS_GAME_ID:
			return RrsExitRouteStates.prepare_state(host, state)
	return RrkExitRouteStates.new().prepare_state(host, state)

func _enter_rr1_state(host: Node, state: String) -> bool:
	var module: Rr1Module = host.module
	if not module.session.has_profile(PROFILE_NAME):
		module.session.create_profile(PROFILE_NAME)
	module.session.set_active_profile(PROFILE_NAME)
	module.session.control_panel_opened_before = true
	var place = state.trim_suffix(RR1_PANEL_STATE)
	if place == "hub":
		module.show_station_hub()
	else:
		module.show_activity(place)
	host.game_host.clock.step_ticks(MID_SEQUENCE_TICKS)
	if state.ends_with(RR1_PANEL_STATE):
		module.open_control_panel(place)
		host.game_host.clock.step_ticks(MID_SEQUENCE_TICKS)
		return module.flow.top_screen().get_script() == Rr1Module.ControlPanel
	return module.flow.top_screen() != null

func _enter_rr2_state(host: Node, state: String) -> bool:
	var routes = Rr2ExitRoutes.new()
	routes.module = host.module
	routes._begin(host)
	routes._prepare_player()
	return routes._enter_state(state)

func _enter_rr3_state(host: Node, state: String) -> bool:
	var routes = Rr3ExitRoutes.new()
	routes.module = host.module
	routes._begin(host)
	routes._prepare_player()
	return routes._enter(state)

func _watch(host: Node, game_id: String, label: String) -> Dictionary:
	var game_host: TlcGameHost = host.game_host
	var leftovers = {
		"host scene": weakref(host),
		"module": weakref(host.module),
		"game host": weakref(game_host),
		"clock": weakref(game_host.clock),
		"sound channel": weakref(game_host.sound),
		"viewport": weakref(host.stage),
		"pack": weakref(game_host.pack),
	}
	if game_host.sound_pool != null:
		leftovers["sound pool"] = weakref(game_host.sound_pool)
	if game_host.music_player != null:
		leftovers["music player"] = weakref(game_host.music_player)
		if not game_host.music_player.is_idle():
			_music_count += 1
	for listened in [game_host.clock.actors_stepping, game_host.clock.ticked, game_host.sound.finished]:
		for connection in listened.get_connections():
			var listener = connection.callable.get_object()
			var script_path = listener.get_script().resource_path
			if script_path.begins_with(GAME_SCRIPT_ROOT) and not script_path.begins_with(GAME_SCRIPT_ROOT + game_id + "/"):
				_problems.append(label + ": " + script_path + " listens to " + str(listened.get_name()))
			leftovers[str(listened.get_name()) + " listener " + str(listener.get_instance_id())] = weakref(listener)
			_listener_count += 1
	for node in host.stage.find_children("*", "Node2D", true, false):
		if node is TlcStage:
			var palette = node.palette_material.get_shader_parameter("palette_texture")
			leftovers["palette material " + str(node.palette_material.get_instance_id())] = weakref(node.palette_material)
			if palette != null:
				leftovers["palette " + str(palette.get_instance_id())] = weakref(palette)
				_palette_count += 1
	if game_host.sound.is_playing():
		_sounding_count += 1
	return leftovers

func _leave(host: Node, label: String) -> void:
	var clock: TlcClock = host.game_host.clock
	var sound: TlcSoundChannel = host.game_host.sound
	var pack: TlcPack = host.game_host.pack
	var sound_pool: TlcSoundPool = host.game_host.sound_pool
	var music_player: TlcMusicPlayer = host.game_host.music_player
	host.module.exit_requested.emit()
	if not clock.is_stopped():
		_problems.append(label + ": clock still running after exit")
	if sound.is_playing() or sound.player.playing:
		_problems.append(label + ": sound still playing after exit")
	if sound_pool != null and not sound_pool.is_idle():
		_problems.append(label + ": sound pool still playing after exit")
	if music_player != null and not music_player.is_idle():
		_problems.append(label + ": music still playing after exit")
	if pack.is_open():
		_problems.append(label + ": pack still open after exit")
