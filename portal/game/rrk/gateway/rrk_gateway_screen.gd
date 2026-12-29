class_name RrkGatewayScreen
extends RrkCampScreen

const BACK_SPOT = "back"
const FORWARD_SPOT = "forward"
const MATTIE_SPOT = "mattie"
const CROW_SPOT = "crow"
const LENNY_SPOT = "lenny"
const CAMPSITE_SCREEN = "campsite"
const ENTRANCE_SCREEN = "entrance"
const IDLE_DRAWS = 8

var path = 1
var puzzle: RrkGatewayPath = null
var cast: RrkGatewayCast = null
var rng = RandomNumberGenerator.new()
var draw_source: Callable = Callable()
var last_draw = -1
var idle_count = 0
var locked = true
var leaving = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	var background = RrkAssets.gateway_background(path)
	show_scene(background, background)
	puzzle = _new_puzzle()
	puzzle.screen = self
	var config = puzzle.cast_config()
	spot_cursors[BACK_SPOT] = RrkAssets.GATEWAY_BACK_CURSORS[path - 1]
	cast = RrkGatewayCast.new()
	cast.build(config, load_sheet, pool, played_clips)
	_add_spots(config)
	puzzle.build(self)
	puzzle.solved.connect(_on_solved)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	refresh_music()
	set_locked(true)
	cast.enter_mattie()
	cast.then(_after_enter)

func _new_puzzle() -> RrkGatewayPath:
	match path:
		RrkAssets.PathNumber.TWO:
			return RrkStairGate.new()
		RrkAssets.PathNumber.THREE:
			return RrkBridgeGate.new()
		RrkAssets.PathNumber.FOUR:
			return RrkLadderGate.new()
		RrkAssets.PathNumber.FIVE:
			return RrkTurtleGate.new()
	return RrkKeyGate.new()

func exit() -> void:
	session().save()
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if cast != null:
		cast.stop_all()
		cast.stop_lenny()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	stage.set_palette(RrkAssets.gateway_background(path))
	free_players()
	if puzzle != null:
		puzzle.release()
	puzzle = null
	cast = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if cast == null:
		return
	if frozen:
		cast.pause()
	else:
		puzzle.resume()
		cast.resume()
		refresh_music()

func handle_back() -> void:
	_leave("back")

func can_open_pop() -> bool:
	return super() and not leaving

func on_pointer(_event: InputEventMouse) -> bool:
	idle_count = 0
	return false

func on_tick() -> void:
	if puzzle != null:
		puzzle.on_tick()
	if locked or cast == null:
		idle_count = 0
		return
	idle_count += 1
	if idle_count >= puzzle.idle_ticks():
		idle_count = 0
		run_idle()

func on_hotspot(spot_name: String) -> void:
	idle_count = 0
	if cast == null or leaving:
		return
	match spot_name:
		BACK_SPOT:
			handle_back()
		FORWARD_SPOT:
			_leave("forward")
		MATTIE_SPOT:
			if puzzle.can_talk(RrkGatewayCast.MATTIE):
				puzzle.interrupt()
				cast.say_mattie(puzzle.mattie_line())
				lock_line()
		CROW_SPOT:
			if puzzle.can_talk(RrkGatewayCast.CROW):
				puzzle.interrupt()
				puzzle.click_crow()
				lock_line()
		LENNY_SPOT:
			click_lenny()
		_:
			if cast.props.has(spot_name):
				cast.press_prop(spot_name)
			else:
				puzzle.click(spot_name)

func click_lenny() -> void:
	var position = session().lenny_next(session().trivia_limit())
	if position >= 1:
		puzzle.interrupt()
		cast.talk_lenny(RrkAssets.lenny_trivia_sound(position - 1))

func run_idle() -> int:
	if cast.is_anyone_playing():
		return -1
	var value = _draw_idle()
	last_draw = value
	var prop_names = puzzle.idle_props()
	if value < prop_names.size():
		cast.press_prop(prop_names[value])
	else:
		puzzle.idle_other(value)
	return value

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if session().music_enabled():
		music.play(RrkAssets.gateway_music(path), true)
	else:
		music.stop()

func _draw_idle() -> int:
	var value = last_draw
	while value == last_draw:
		value = draw_source.call() if draw_source.is_valid() else rng.randi_range(0, puzzle.idle_draws() - 1)
	return value

func _after_enter() -> void:
	var first_visit = not session().visited(puzzle.visited_index())
	if first_visit:
		session().mark_visited(puzzle.visited_index())
	puzzle.play_entry(first_visit)

func lock_line() -> void:
	if not puzzle.locks_lines():
		return
	set_locked(true)
	cast.then(set_locked.bind(false))

func _add_spots(config: Dictionary) -> void:
	var layers = {BACK_SPOT: layer_base + config.get("back_region_layer", 0), LENNY_SPOT: cast.lenny.z_index, CROW_SPOT: cast.crow.z_index, MATTIE_SPOT: cast.mattie.z_index}
	for prop_name in cast.props:
		layers[prop_name] = cast.props[prop_name].player.z_index
	var spot_names = layers.keys()
	spot_names.sort_custom(func(left, right): return layers[left] < layers[right])
	for spot_name in spot_names:
		_add_spot(spot_name, config)

func _add_spot(spot_name: String, config: Dictionary) -> void:
	match spot_name:
		BACK_SPOT:
			hotspots.add_rect(BACK_SPOT, config.back_region)
		LENNY_SPOT:
			hotspots.add_rect(LENNY_SPOT, Rect2i(cast.lenny.placed_position(), cast.lenny.cel_regions[0].size))
		CROW_SPOT:
			_add_following_spot(CROW_SPOT, cast.crow)
		MATTIE_SPOT:
			_add_following_spot(MATTIE_SPOT, cast.mattie)
		_:
			if cast.props[spot_name].follows:
				_add_following_spot(spot_name, cast.props[spot_name].player)
			else:
				hotspots.add_rect(spot_name, cast.prop_rect(spot_name))

func _add_following_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_over.bind(player))

func _is_over(point: Variant, player: RrkAnimationPlayer) -> bool:
	if not player.visible or player.current_cel < 0:
		return false
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size).has_point(point)

func _leave(direction: String) -> void:
	if locked or leaving or cast == null:
		return
	leaving = true
	set_locked(true)
	hotspots.set_enabled(FORWARD_SPOT, false)
	cast.stop_all()
	cast.stop_lenny()
	cast.walk_mattie(direction)
	if direction == "back":
		cast.then(module.replace_screen.bind(CAMPSITE_SCREEN, path))
	else:
		cast.then(module.replace_screen.bind(ENTRANCE_SCREEN, path))

func set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _on_solved() -> void:
	hotspots.add_rect(FORWARD_SPOT, puzzle.forward_region())
	spot_cursors[FORWARD_SPOT] = RrkAssets.GATEWAY_FORWARD_CURSORS[path - 1]

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if cast != null:
		cast.on_sound_finished(finished_handle)
