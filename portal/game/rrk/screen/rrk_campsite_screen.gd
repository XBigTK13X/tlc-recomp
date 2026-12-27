class_name RrkCampsiteScreen
extends RrkScreen

const SIGN_PREFIX = "sign_"
const SPEAKER_SPOT = "speaker"
const LIST_SPOT = "list"
const JUKEBOX_SPOT = "jukebox"
const LITTLE_POP_SPOT = "little_pop"
const BUBBLE_SPOT = "bubble"
const MATTIE_SPOT = "mattie"
const CHARLIE_SPOT = "charlie"
const QUIT_SPOT = "quit"
const TRAIL_SCREEN = "trail"
const LIST_SCREEN = "supplies_list"
const DANCE_HALL_SCREEN = "dance_hall"
const POP_SCREEN = "pop"
const QUIT_SCREEN = "quit_box"
const SIGN_SEQUENCE = "Go"
const OWL_SEQUENCE = "FromOwl"
const ARRIVAL_PREFIX = "FromP"
const WALK_IN_FIRST_MODE = 1
const WALK_IN_LAST_MODE = 5
const OWL_FIRST_MODE = 7
const OWL_LAST_MODE = 11
const OWL_MODE_OFFSET = 6
const REMINDER_VALUES = 3
const REMINDER_MATTIE = 1
const REMINDER_CHARLIE = 2
const REMINDER_RETRIES = 8
const IDLE_REMINDER_TICKS = 80

var mode = 0
var cast: RrkCampsiteCast = null
var items: RrkCampsiteItems = null
var locked = false
var leaving = false
var radio_pending = false
var hover_narration = true
var mattie_cycle = 1
var charlie_cycle = 1
var played_clips: Array = []
var narrated: Array = []
var last_reminder = -1
var reminder_source: Callable = Callable()
var bubble: RrkAnimationPlayer = null
var owl: RrkAnimationPlayer = null
var sign_players: Array = []
var fixtures: Dictionary = {}
var radio_handle = TlcSoundPool.NO_HANDLE
var _pool: TlcSoundPool = null
var _players: Array = []
var _rng = RandomNumberGenerator.new()
var _idle_ticks = 0

static func is_walk_in_mode(arrival_mode: int) -> bool:
	return arrival_mode >= WALK_IN_FIRST_MODE and arrival_mode <= WALK_IN_LAST_MODE

static func is_owl_mode(arrival_mode: int) -> bool:
	return arrival_mode >= OWL_FIRST_MODE and arrival_mode <= OWL_LAST_MODE

static func sign_spot(path: int) -> String:
	return SIGN_PREFIX + str(path)

func enter() -> void:
	allows_pop = true
	show_scene(RrkAssets.CAMPSITE_PALETTE, RrkAssets.CAMPSITE_BACKGROUND)
	_pool = module.host.use_sound_pool()
	_pool.finished.connect(_on_sound_finished)
	_rng.randomize()
	var loader = Callable(self, "load_sheet")
	cast = RrkCampsiteCast.new()
	cast.build(loader, _pool)
	cast.clip_finished.connect(_on_clip_finished)
	items = RrkCampsiteItems.new()
	items.build(loader, module.session)
	_build_fixtures(loader)
	_build_hotspots()
	hotspots.entered.connect(_on_entered)
	hotspots.activated.connect(_on_activated)
	hotspots.bind_key(KEY_ESCAPE, QUIT_SPOT)
	_arrive()
	refresh_music()

func exit() -> void:
	if _pool != null and _pool.finished.is_connected(_on_sound_finished):
		_pool.finished.disconnect(_on_sound_finished)
	if hotspots.entered.is_connected(_on_entered):
		hotspots.entered.disconnect(_on_entered)
	if hotspots.activated.is_connected(_on_activated):
		hotspots.activated.disconnect(_on_activated)
	if _pool != null:
		_pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	for player in _players:
		player.get_parent().remove_child(player)
		player.free()
	_players.clear()
	cast = null
	items = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if cast == null:
		return
	if frozen:
		cast.stop_clips()
		cast.stop_lenny()
	for player in _players:
		player.paused = frozen
	if not frozen:
		refresh_music()

func handle_back() -> void:
	ask_to_quit()

func on_tick() -> void:
	if locked or cast == null:
		return
	_idle_ticks += 1
	if _idle_ticks >= IDLE_REMINDER_TICKS:
		_idle_ticks = 0
		run_idle_reminder()

func on_key_event(event: InputEventKey) -> bool:
	if event.ctrl_pressed and event.keycode == KEY_P:
		open_pop()
		return true
	return false

func on_hotspot(spot_name: String) -> void:
	if spot_name.begins_with(SIGN_PREFIX):
		press_sign(int(spot_name.trim_prefix(SIGN_PREFIX)))
	elif spot_name.begins_with(RrkCampsiteItems.SPOT_PREFIX):
		var parts = spot_name.trim_prefix(RrkCampsiteItems.SPOT_PREFIX).split("_")
		items.click(int(parts[0]), int(parts[1]))
	else:
		match spot_name:
			SPEAKER_SPOT:
				click_lenny()
			LIST_SPOT:
				open_list()
			JUKEBOX_SPOT:
				click_radio()
			LITTLE_POP_SPOT:
				show_bubble()
			BUBBLE_SPOT:
				hide_bubble()
			MATTIE_SPOT:
				click_mattie()
			CHARLIE_SPOT:
				click_charlie()
			QUIT_SPOT:
				ask_to_quit()

func load_sheet(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player = RrkSheetLoader.player(module.host.pack, sheet_key, _pool)
	if player == null:
		return null
	stage.actor_layer.add_child(player)
	player.z_index = layer_base + layer
	player.set_placed_position(RrkSheetLoader.home_position(player))
	player.show_cel(0)
	_players.append(player)
	return player

func advance_animation(milliseconds: int) -> void:
	for player in _players:
		player.advance(milliseconds)

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if not module.session.music_enabled():
		if music.current_key() == RrkAssets.CAMPSITE_MUSIC:
			music.stop()
		return
	if music.is_idle() or music.current_key() != RrkAssets.CAMPSITE_MUSIC:
		music.play(RrkAssets.CAMPSITE_MUSIC, true)

func press_sign(path: int) -> void:
	if locked or leaving or path < 1 or path > RrkAssets.PATH_COUNT:
		return
	module.session.last_sign_path = path
	hover_narration = false
	_set_locked(true)
	cast.stop_lenny()
	cast.stop_clips()
	leaving = true
	cast.walk_off(path, layer_base + RrkAssets.CAMPSITE_WALK_Z[path - 1])

func click_lenny() -> void:
	var position = module.session.lenny_next(RrkSession.CAMPSITE_TRIVIA_LIMIT)
	if position < 1:
		return
	var key = RrkAssets.lenny_trivia_sound(position - 1)
	played_clips.append(key)
	cast.lenny_talk(key)

func click_mattie() -> void:
	var key = RrkAssets.CAMPSITE_MATTIE_GOAL_SOUNDS[mattie_cycle - 1]
	mattie_cycle = mattie_cycle % RrkAssets.CAMPSITE_MATTIE_GOAL_SOUNDS.size() + 1
	cast.stop_clips()
	played_clips.append(key)
	cast.talk(RrkCampsiteCast.Side.MATTIE, RrkCampsiteCast.TALK_INDEX, key)

func click_charlie() -> void:
	if cast.is_busy(RrkCampsiteCast.Side.MATTIE):
		return
	cast.stop_side(RrkCampsiteCast.Side.CHARLIE)
	if charlie_cycle == 1:
		charlie_cycle = 2
		played_clips.append(RrkAssets.CAMPSITE_CHARLIE_SOUND)
		cast.talk(RrkCampsiteCast.Side.CHARLIE, RrkCampsiteCast.CHARLIE_TALK_INDEX, RrkAssets.CAMPSITE_CHARLIE_SOUND)
	else:
		charlie_cycle = 1
		cast.play(RrkCampsiteCast.Side.CHARLIE, RrkCampsiteCast.MOVIE_INDEX, RrkCampsiteCast.MOVIE_SEQUENCE)
		cast.play(RrkCampsiteCast.Side.MATTIE, RrkCampsiteCast.MOVIE_INDEX, RrkCampsiteCast.MOVIE_SEQUENCE)

func click_radio() -> void:
	if locked:
		return
	radio_pending = true
	_set_locked(true)
	played_clips.append(RrkAssets.CAMPSITE_RADIO_SOUND)
	radio_handle = cast.talk(RrkCampsiteCast.Side.CHARLIE, RrkCampsiteCast.CHARLIE_TALK_INDEX, RrkAssets.CAMPSITE_RADIO_SOUND)

func open_list() -> void:
	module.show_screen(LIST_SCREEN)

func open_pop() -> void:
	if locked or leaving or not RrkPopRules.can_open(module.session, "campsite"):
		return
	module.show_screen(POP_SCREEN)

func ask_to_quit() -> void:
	if locked:
		return
	module.show_screen(QUIT_SCREEN)

func show_bubble() -> void:
	if bubble == null:
		bubble = load_sheet(RrkAssets.CAMPSITE_BUBBLE, RrkAssets.CAMPSITE_BUBBLE_LAYER)
	if bubble != null:
		bubble.visible = true
	if not hotspots.has_spot(BUBBLE_SPOT):
		hotspots.add_rect(BUBBLE_SPOT, full_screen())
		spot_cursors[BUBBLE_SPOT] = RrkAssets.CURSOR_ARROW

func hide_bubble() -> void:
	if bubble != null:
		bubble.visible = false
	hotspots.remove(BUBBLE_SPOT)

func bubble_shown() -> bool:
	return bubble != null and bubble.visible

func run_idle_reminder() -> int:
	if cast.lenny_talking():
		return -1
	var value = _draw_reminder()
	last_reminder = value
	if value == REMINDER_MATTIE and not cast.is_busy(RrkCampsiteCast.Side.MATTIE):
		cast.play(RrkCampsiteCast.Side.MATTIE, RrkCampsiteCast.IDLE_INDEX, RrkCampsiteCast.IDLE_SEQUENCE)
	elif value == REMINDER_CHARLIE and not cast.is_busy(RrkCampsiteCast.Side.CHARLIE):
		cast.play(RrkCampsiteCast.Side.CHARLIE, RrkCampsiteCast.IDLE_INDEX, RrkCampsiteCast.IDLE_SEQUENCE)
	return value

func _draw_reminder() -> int:
	for attempt in REMINDER_RETRIES:
		var value = reminder_source.call() if reminder_source.is_valid() else _rng.randi_range(0, REMINDER_VALUES - 1)
		if value != last_reminder:
			return value
	return (last_reminder + 1) % REMINDER_VALUES

func _set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _arrive() -> void:
	if is_walk_in_mode(mode):
		_set_locked(true)
		cast.hide_side(RrkCampsiteCast.Side.MATTIE)
		cast.play(RrkCampsiteCast.Side.MATTIE, RrkCampsiteCast.ENTER_INDEX, ARRIVAL_PREFIX + str(mode))
		cast.players(RrkCampsiteCast.Side.MATTIE)[RrkCampsiteCast.ENTER_INDEX].z_index = layer_base + RrkAssets.CAMPSITE_WALK_Z[mode - 1]
	elif is_owl_mode(mode):
		_set_locked(true)
		cast.hide_side(RrkCampsiteCast.Side.MATTIE)
		owl = load_sheet(RrkAssets.CAMPSITE_BIRD, RrkAssets.CAMPSITE_OWL_LAYER)
		if owl != null:
			owl.sequence_finished.connect(_on_owl_finished)
			owl.play_sequence(OWL_SEQUENCE)

func _finish_arrival() -> void:
	if leaving:
		return
	cast.show_idle()
	_set_locked(false)
	cast.announce(module.session.announcement_code())

func _on_owl_finished(_sequence_name: String) -> void:
	owl.visible = false
	_finish_arrival()

func _on_clip_finished(side: int, _index: int, sequence_name: String) -> void:
	if side == RrkCampsiteCast.Side.MATTIE and sequence_name.begins_with(ARRIVAL_PREFIX):
		_finish_arrival()
	elif side == RrkCampsiteCast.Side.MATTIE and sequence_name.begins_with(RrkCampsiteCast.WALK_OFF_PREFIX):
		var path = int(sequence_name.trim_prefix(RrkCampsiteCast.WALK_OFF_PREFIX))
		module.session.take_departure_snapshot(path)
		module.replace_screen(TRAIL_SCREEN, path)

func _on_sound_finished(handle: int, _key: String) -> void:
	if cast == null:
		return
	cast.on_sound_finished(handle)
	if radio_pending and handle == radio_handle:
		radio_pending = false
		module.replace_screen(DANCE_HALL_SCREEN, 0)

func _on_entered(spot_name: String) -> void:
	if not hover_narration or locked or not spot_name.begins_with(SIGN_PREFIX):
		return
	var path = int(spot_name.trim_prefix(SIGN_PREFIX))
	if narrated.has(path):
		return
	narrated.append(path)
	_pool.play(RrkAssets.campsite_sign_narration(path - 1), TlcSoundChannel.Category.SPEECH)
	if sign_players[path - 1] != null:
		sign_players[path - 1].play_sequence(SIGN_SEQUENCE)

func _on_activated(_spot_name: String) -> void:
	_idle_ticks = 0

func _build_fixtures(loader: Callable) -> void:
	for path in range(1, RrkAssets.PATH_COUNT + 1):
		sign_players.append(loader.call(RrkAssets.campsite_sign_sheet(path), RrkAssets.CAMPSITE_SIGN_Z[path - 1]))
	fixtures[LIST_SPOT] = loader.call(RrkAssets.CAMPSITE_LIST, RrkAssets.CAMPSITE_FIXTURE_LAYER)
	fixtures[JUKEBOX_SPOT] = loader.call(RrkAssets.CAMPSITE_JUKEBOX, RrkAssets.CAMPSITE_FIXTURE_LAYER)
	fixtures[LITTLE_POP_SPOT] = loader.call(RrkAssets.CAMPSITE_LITTLE_POP, RrkAssets.CAMPSITE_FIXTURE_LAYER)

func _build_hotspots() -> void:
	for layer in RrkAssets.CAMPSITE_FIXTURE_LAYER + 1:
		items.add_hotspots(hotspots, layer)
		if layer == RrkAssets.CAMPSITE_MATTIE_LAYER:
			hotspots.add_rect(MATTIE_SPOT, cast.idle_rect(RrkCampsiteCast.Side.MATTIE))
		if layer == RrkAssets.CAMPSITE_CHARLIE_LAYER:
			hotspots.add_rect(CHARLIE_SPOT, cast.idle_rect(RrkCampsiteCast.Side.CHARLIE))
		for path in range(1, RrkAssets.PATH_COUNT + 1):
			if RrkAssets.CAMPSITE_SIGN_Z[path - 1] == layer:
				hotspots.add_rect(sign_spot(path), RrkAssets.CAMPSITE_SIGN_REGIONS[path - 1])
				spot_cursors[sign_spot(path)] = RrkAssets.CAMPSITE_SIGN_CURSORS[path - 1]
	for spot_name in [JUKEBOX_SPOT, LIST_SPOT, LITTLE_POP_SPOT]:
		var player: RrkAnimationPlayer = fixtures[spot_name]
		hotspots.add_rect(spot_name, Rect2i(player.placed_position(), player.cel_regions[0].size))
	hotspots.add_rect(SPEAKER_SPOT, Rect2i(cast.lenny.placed_position(), cast.lenny.cel_regions[0].size))
	add_button_face(LITTLE_POP_SPOT, fixtures[LITTLE_POP_SPOT], 0, true)
