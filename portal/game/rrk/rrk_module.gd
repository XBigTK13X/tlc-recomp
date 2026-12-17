class_name RrkModule
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rrk/screen/rrk_placeholder_screen.gd")

const FIRST_SCREEN = "intro"
const BASE_SCREENS = ["intro", "sign_in", "team_screen", "practice", "campsite", "owl_ride", "progress", "dance_hall", "closing", "trail", "gateway", "entrance", "play_and_learn", "skill_site", "site_cut"]
const OVERLAY_SCREENS = ["sign_in_remove", "sign_in_replay", "supplies_list", "level_set", "pop", "pop_education", "quit_box", "spike_speed", "kids_screen"]
const PATH_SCREENS = ["trail", "gateway", "entrance", "play_and_learn", "skill_site"]

var session: RrkSession = null
var current_route: Dictionary = {}
var _words: RrkWords = null
var _history: Array = []

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(RrkAssets.PLACEHOLDER_BACKGROUND, RrkAssets.PLACEHOLDER_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

static func screen_names() -> Array:
	return BASE_SCREENS + OVERLAY_SCREENS

static func is_known_screen(screen_name: String) -> bool:
	return BASE_SCREENS.has(screen_name) or OVERLAY_SCREENS.has(screen_name)

func native_size() -> Vector2i:
	return RrkAssets.NATIVE_SIZE

func start(game_host: TlcGameHost) -> void:
	session = RrkSession.load_from(game_host.save_directory)
	start_shell(game_host)
	_enter_route({"name": FIRST_SCREEN, "path": 0})

func handle_back() -> bool:
	go_back()
	return true

func words() -> RrkWords:
	if _words == null:
		_words = RrkWords.from_pack(host.pack)
	return _words

func sign_in(profile_name: String) -> bool:
	if not session.set_active_profile(profile_name):
		return false
	session.save()
	return true

func show_screen(screen_name: String, path: int = 0) -> bool:
	if not is_known_screen(screen_name):
		return false
	if PATH_SCREENS.has(screen_name) and not RrkProgress.valid_path(path):
		return false
	_request(_enter_route.bind({"name": screen_name, "path": path}))
	return true

func go_back() -> void:
	if not flow.overlays().is_empty():
		close_overlay()
	elif _history.is_empty():
		leave_game()
	else:
		var previous = _history.pop_back()
		_request(_enter_route.bind(previous, false))

func _enter_route(route: Dictionary, remember: bool = true) -> void:
	if _shut_down or _leaving:
		return
	if OVERLAY_SCREENS.has(route.name):
		flow.push_overlay(_placeholder(route, true))
		return
	if remember and not current_route.is_empty():
		_history.append(current_route)
	current_route = route
	flow.goto(_placeholder(route, false))

func _placeholder(route: Dictionary, overlay: bool) -> RrkScreen:
	var screen: RrkPlaceholderScreen = PlaceholderScreen.new()
	screen.module = self
	screen.screen_name = route.name
	screen.path = route.path
	screen.is_overlay = overlay
	return screen

func _save_state() -> void:
	if session != null:
		session.save()
