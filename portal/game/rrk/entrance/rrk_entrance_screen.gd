class_name RrkEntranceScreen
extends RrkCampScreen

const WEST_SPOT = "campsite"
const SOUTHEAST_SPOT = "skill_site"
const CAMPSITE_SCREEN = "campsite"
const SITE_SCREEN = "skill_site"
const CAMPSITE_MODE = 1

var path = 1
var arrival: RrkEntranceRules.Arrival = RrkEntranceRules.Arrival.GATEWAY
var saved_arrival: RrkEntranceRules.Arrival = RrkEntranceRules.Arrival.GATEWAY
var reader_present = true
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
	scene = RrkCampEntrance.new()
	scene.screen = self
	show_scene(scene.background(), scene.background())
	hotspots.add_rect(WEST_SPOT, scene.west_region())
	hotspots.add_rect(SOUTHEAST_SPOT, scene.southeast_region())
	queue = RrkEntranceQueue.new()
	props = RrkEntranceProps.new()
	props.build(self, scene)
	scene.build()
	hotspots.bind_key(KEY_ESCAPE, WEST_SPOT)
	hotspots.entered.connect(_on_entered)
	refresh_music()
	_arrive()

func exit() -> void:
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
		WEST_SPOT:
			_leave(RrkEntranceRules.Exit.CAMPSITE)
		SOUTHEAST_SPOT:
			_leave(RrkEntranceRules.Exit.SKILL_SITE)
		RrkEntranceProps.CLOCK_SPOT:
			module.open_learn(path, arrival, reader_present)
		RrkEntranceProps.LENNY_SPOT:
			props.click_lenny()
		_:
			if props.props.has(spot_name):
				props.press(spot_name)
			else:
				scene.click(spot_name)

func run_idle() -> int:
	if props.is_lenny_busy():
		return -1
	last_draw = RrkEntranceRules.draw_idle(last_draw, rng)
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
		_set_locked(false)
		scene.arrive_from_learn()
		return
	_set_locked(true)
	if arrival == RrkEntranceRules.Arrival.SKILL_SITE:
		_queue_story()
		queue.then(scene.arrive_from_site)
	else:
		scene.arrive_from_gateway()
	queue.then(_set_locked.bind(false))

func _queue_story() -> void:
	if not session().story_due():
		return
	var clip = session().next_story_clip()
	queue.together([], [[props.lenny_talker, RrkAssets.lenny_story_sound(clip - 1)]])

func _leave(way: RrkEntranceRules.Exit) -> void:
	if locked or leaving or scene == null:
		return
	leaving = true
	_set_locked(true)
	props.stop_lenny()
	queue.clear()
	scene.stop_cast()
	scene.leave(way)
	if way == RrkEntranceRules.Exit.SKILL_SITE:
		_queue_story()
		queue.then(module.open_site_from_entrance.bind(path))
	else:
		queue.then(module.replace_screen.bind(CAMPSITE_SCREEN, CAMPSITE_MODE))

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
