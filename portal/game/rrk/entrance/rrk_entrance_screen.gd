class_name RrkEntranceScreen
extends RrkCampScreen

const CAMPSITE_SPOT = "campsite"
const SITE_SPOT = "skill_site"
const LEARN_SPOT = "play_and_learn"
const CAMPSITE_SCREEN = "campsite"
const SITE_SCREEN = "skill_site"

var path = 1
var arrival: RrkEntranceRules.Arrival = RrkEntranceRules.Arrival.GATEWAY
var saved_arrival: RrkEntranceRules.Arrival = RrkEntranceRules.Arrival.GATEWAY
var host_present = true
var scene: RrkEntrancePath = null
var props: RrkEntranceProps = null
var queue: RrkEntranceQueue = null
var rng = RandomNumberGenerator.new()
var last_draw = -1
var idle_count = 0
var locked = true
var leaving = false

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	scene = _path_object()
	scene.screen = self
	show_scene(scene.background(), scene.background())
	hotspots.add_rect(CAMPSITE_SPOT, scene.campsite_region())
	spot_cursors[CAMPSITE_SPOT] = RrkAssets.ENTRANCE_CAMPSITE_CURSORS[path - 1]
	hotspots.add_rect(SITE_SPOT, scene.site_region())
	spot_cursors[SITE_SPOT] = RrkAssets.ENTRANCE_SITE_CURSORS[path - 1]
	if scene.learn_region().has_area():
		hotspots.add_rect(LEARN_SPOT, scene.learn_region())
		spot_cursors[LEARN_SPOT] = RrkAssets.ENTRANCE_LEARN_CURSOR
	queue = RrkEntranceQueue.new()
	props = RrkEntranceProps.new()
	props.build(self, scene)
	scene.build()
	_order_spots()
	hotspots.bind_key(KEY_ESCAPE, CAMPSITE_SPOT)
	hotspots.entered.connect(_on_entered)
	refresh_music()
	_arrive()

func load_sheet(sheet_key: String, retail_layer: int) -> RrkAnimationPlayer:
	return super(sheet_key, RrkAssets.ENTRANCE_DEPTH_BASE - retail_layer)

func _order_spots() -> void:
	var layers = scene.spot_layers()
	if layers.is_empty():
		return
	layers[RrkEntranceProps.LENNY_SPOT] = scene.lenny_layer()
	layers[RrkEntranceProps.CLOCK_SPOT] = scene.clock_layer()
	for prop in scene.prop_table():
		layers[prop.name] = prop.layer
	hotspots.order_by(func(spot_name): return -layers.get(spot_name, RrkAssets.ENTRANCE_REGION_LAYER + 0.5))

func _path_object() -> RrkEntrancePath:
	match path:
		RrkAssets.PathNumber.TWO:
			return RrkDinerEntrance.new()
		RrkAssets.PathNumber.THREE:
			return RrkLumberEntrance.new()
		RrkAssets.PathNumber.FOUR:
			return RrkPaintEntrance.new()
		RrkAssets.PathNumber.FIVE:
			return RrkLakeEntrance.new()
		_:
			return RrkCampEntrance.new()

func exit() -> void:
	if scene != null:
		scene.remember()
	session().save()
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if hotspots.entered.is_connected(_on_entered):
		hotspots.entered.disconnect(_on_entered)
	if queue != null:
		queue.clear()
	if scene != null:
		scene.stop_cast()
		props.stop_lenny()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	if scene != null:
		stage.set_palette(scene.background())
		scene.release()
	free_players()
	scene = null
	props = null
	queue = null

func handle_back() -> void:
	_leave(RrkEntranceRules.Exit.CAMPSITE)

func on_pointer(_event: InputEventMouse) -> bool:
	idle_count = 0
	return false

func on_tick() -> void:
	if locked or scene == null:
		idle_count = 0
		return
	idle_count += 1
	if idle_count >= scene.idle_ticks():
		idle_count = 0
		run_idle()

func on_hotspot(spot_name: String) -> void:
	idle_count = 0
	if locked or leaving or scene == null:
		return
	match spot_name:
		CAMPSITE_SPOT:
			_leave(RrkEntranceRules.Exit.CAMPSITE)
		SITE_SPOT:
			_leave(RrkEntranceRules.Exit.SKILL_SITE)
		RrkEntranceProps.CLOCK_SPOT:
			module.open_learn(path, arrival, host_present)
		LEARN_SPOT:
			_leave_to_learn()
		RrkEntranceProps.LENNY_SPOT:
			scene.interrupt_for_lenny()
			props.click_lenny()
		_:
			if props.props.has(spot_name):
				props.press(spot_name)
			else:
				scene.click(spot_name)

func run_idle() -> int:
	if props.is_lenny_busy():
		return -1
	var avoided = -1 if scene.idle_repeats() else last_draw
	last_draw = RrkEntranceRules.draw_idle(avoided, rng, scene.idle_draws())
	scene.idle(last_draw)
	return last_draw

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if session().music_enabled():
		music.play(scene.music(), true)
	else:
		music.stop()

func _arrive() -> void:
	var returning = arrival == RrkEntranceRules.Arrival.LEARN
	arrival = RrkEntranceRules.restored_arrival(arrival, saved_arrival)
	if returning:
		run_locked(scene.arrive_from_learn)
		return
	_set_locked(true)
	if arrival == RrkEntranceRules.Arrival.SKILL_SITE:
		scene.prepare_site_arrival()
		_queue_story()
		queue.then(_walk_in_from_site)
		return
	scene.arrive_from_gateway()
	queue.then(_set_locked.bind(false))

func _walk_in_from_site() -> void:
	scene.arrive_from_site()
	queue.then(_set_locked.bind(false))

func run_locked(add_steps: Callable) -> void:
	_set_locked(true)
	add_steps.call()
	queue.then(_set_locked.bind(false))

func story_talks() -> Array:
	if not session().story_due():
		return []
	var clip = session().next_story_clip()
	return [[props.lenny_talker, RrkAssets.lenny_story_sound(clip - 1)]]

func _queue_story() -> void:
	var talks = story_talks()
	if not talks.is_empty():
		queue.together([], talks)

func _leave_to_learn() -> void:
	_begin_leaving()
	scene.leave_for_learn()
	queue.then(module.open_learn.bind(path, arrival, host_present))

func _begin_leaving() -> void:
	leaving = true
	_set_locked(true)
	props.stop_lenny()
	queue.clear()
	scene.stop_cast()

func _leave(way: RrkEntranceRules.Exit) -> void:
	if locked or leaving or scene == null:
		return
	_begin_leaving()
	scene.leave(way)
	if way == RrkEntranceRules.Exit.SKILL_SITE:
		if scene.story_follows_walk():
			_queue_story()
		queue.then(module.open_site_from_entrance.bind(path))
	else:
		queue.then(module.replace_screen.bind(CAMPSITE_SCREEN, path))

func _set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _on_entered(spot_name: String) -> void:
	if spot_name == RrkEntranceProps.CLOCK_SPOT and not locked:
		props.hover_clock(scene.clock_line())

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if scene == null:
		return
	props.lenny_talker.on_sound_finished(finished_handle)
	scene.on_sound_finished(finished_handle)
