class_name RrkTrailScreen
extends RrkCampScreen

const GATEWAY_SCREEN = "gateway"
const SKIP_SPOT = "skip"

var path = 1
var walker: RrkAnimationPlayer = null
var leaving = false

func enter() -> void:
	pool = module.host.use_sound_pool()
	show_scene(RrkAssets.trail_background(path), RrkAssets.trail_background(path))
	if session().music_enabled():
		module.host.use_music_player().play(RrkAssets.trail_music(path))
	walker = load_sheet(RrkAssets.trail_sheet(path), RrkAssets.TRAIL_LAYER)
	walker.rewinds = false
	if path == RrkAssets.PathNumber.THREE:
		walker.sound_pool = null
	walker.sequence_finished.connect(_on_walk_finished)
	walker.play_sequence(RrkAssets.trail_walk_sequence(path))
	hotspots.add_predicate(SKIP_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), _is_clear_of_walker)
	default_cursor = RrkAssets.CURSOR_ARROW

func exit() -> void:
	var music = module.host.music_player
	if music != null and music.current_key() == RrkAssets.trail_music(path):
		music.stop()
	free_players()
	walker = null

func handle_back() -> void:
	pass

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		go_on()

func go_on() -> void:
	if leaving:
		return
	leaving = true
	module.replace_screen(GATEWAY_SCREEN, path)

func _is_clear_of_walker(point: Variant) -> bool:
	return not walker.current_cel_pixel(Vector2(point))

func _on_walk_finished(_sequence_name: String) -> void:
	go_on()
