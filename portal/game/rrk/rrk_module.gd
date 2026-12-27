class_name RrkModule
extends TlcShellModule

const IntroScreen = preload("res://game/rrk/screen/rrk_intro_screen.gd")
const SignInScreen = preload("res://game/rrk/screen/rrk_sign_in_screen.gd")
const PracticeScreen = preload("res://game/rrk/screen/rrk_practice_screen.gd")
const SignInRemoveScreen = preload("res://game/rrk/screen/rrk_sign_in_remove_screen.gd")
const SignInReplayScreen = preload("res://game/rrk/screen/rrk_sign_in_replay_screen.gd")
const CampsiteScreen = preload("res://game/rrk/screen/rrk_campsite_screen.gd")
const SuppliesListScreen = preload("res://game/rrk/camp/rrk_supplies_list_screen.gd")
const LevelSetScreen = preload("res://game/rrk/camp/rrk_level_set_screen.gd")
const OwlRideScreen = preload("res://game/rrk/camp/rrk_owl_ride_screen.gd")
const PopScreen = preload("res://game/rrk/pop/rrk_pop_screen.gd")
const ProgressScreen = preload("res://game/rrk/progress/rrk_progress_screen.gd")
const QuitScreen = preload("res://game/rrk/screen/rrk_quit_screen.gd")
const DanceHallScreen = preload("res://game/rrk/dance_hall/rrk_dance_hall_screen.gd")
const TrailScreen = preload("res://game/rrk/trail/rrk_trail_screen.gd")
const GatewayScreen = preload("res://game/rrk/gateway/rrk_gateway_screen.gd")
const EntranceScreen = preload("res://game/rrk/entrance/rrk_entrance_screen.gd")
const CampClockScreen = preload("res://game/rrk/camp_clock/rrk_camp_clock_screen.gd")
const CanoeMatchScreen = preload("res://game/rrk/canoe_match/rrk_canoe_match_screen.gd")
const CountingLakeScreen = preload("res://game/rrk/counting_lake/rrk_counting_lake_screen.gd")
const SpikeSpeedScreen = preload("res://game/rrk/counting_lake/rrk_spike_speed_screen.gd")
const ActionReactionScreen = preload("res://game/rrk/action_reaction/rrk_action_reaction_screen.gd")
const SeasonsScrapbookScreen = preload("res://game/rrk/seasons_scrapbook/rrk_seasons_scrapbook_screen.gd")
const DinerLineupScreen = preload("res://game/rrk/diner_lineup/rrk_diner_lineup_screen.gd")
const DinerCutScreen = preload("res://game/rrk/diner_lineup/rrk_diner_cut_screen.gd")
const NumberLumberScreen = preload("res://game/rrk/number_lumber/rrk_number_lumber_screen.gd")
const PlayfulPaintingScreen = preload("res://game/rrk/playful_painting/rrk_playful_painting_screen.gd")
const CampLibraryScreen = preload("res://game/rrk/camp_library/rrk_camp_library_screen.gd")
const GetYourBearingsScreen = preload("res://game/rrk/get_your_bearings/rrk_get_your_bearings_screen.gd")
const ClosingScreen = preload("res://game/rrk/closing/rrk_closing_screen.gd")

const FIRST_SCREEN = "intro"
const BASE_SCREENS = ["intro", "sign_in", "practice", "campsite", "owl_ride", "progress", "dance_hall", "closing", "trail", "gateway", "entrance", "play_and_learn", "skill_site", "site_cut"]
const OVERLAY_SCREENS = ["sign_in_remove", "sign_in_replay", "supplies_list", "level_set", "pop", "quit_box", "spike_speed"]
const PATH_SCREENS = ["trail", "gateway", "entrance", "play_and_learn", "skill_site"]

var session: RrkSession = null
var current_route: Dictionary = {}
var _words: RrkWords = null
var _history: Array = []
var cursors: TlcCursors = null

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(RrkAssets.LAUNCHER_BACKGROUND, RrkAssets.LAUNCHER_PALETTE)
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
	_load_cursors()
	_enter_route({"name": FIRST_SCREEN, "path": 0})

func _process(_delta: float) -> void:
	update_cursor()

func update_cursor() -> void:
	var top = flow.top_screen() if flow != null else null
	if cursors == null or top == null:
		return
	if top is RrkCampScreen and top.cursor_hidden:
		cursors.hide_cursor()
		return
	cursors.show_cursor()
	cursors.set_cursor(top.shown_cursor())

func handle_back() -> bool:
	var top = flow.top_screen() if flow != null else null
	if top != null and top.has_method("handle_back"):
		top.handle_back()
		return true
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
	if not _can_show(screen_name, path):
		return false
	_request(_enter_route.bind({"name": screen_name, "path": path}))
	return true

func replace_screen(screen_name: String, path: int = 0) -> bool:
	if not _can_show(screen_name, path):
		return false
	_request(_enter_route.bind({"name": screen_name, "path": path}, false))
	return true

func show_entrance(path: int, arrival: RrkEntranceRules.Arrival, saved_arrival: RrkEntranceRules.Arrival, host_present: bool) -> bool:
	if not RrkProgress.valid_path(path):
		return false
	_request(_enter_route.bind({"name": "entrance", "path": path, "arrival": arrival, "saved_arrival": saved_arrival, "host_present": host_present}, false))
	return true

func open_learn(path: int, arrival: RrkEntranceRules.Arrival, host_present: bool) -> void:
	_request(_enter_route.bind({"name": "play_and_learn", "path": path, "arrival": arrival, "host_present": host_present}, false))

func return_from_learn() -> bool:
	if current_route.get("name", "") != "play_and_learn" or not current_route.has("arrival"):
		return false
	return show_entrance(current_route.path, RrkEntranceRules.Arrival.LEARN, current_route.arrival, current_route.host_present)

func open_site_from_entrance(path: int) -> void:
	_request(_enter_route.bind({"name": "skill_site", "path": path, "from_entrance": true}, false))

func return_from_site() -> bool:
	if current_route.get("name", "") != "skill_site" or not current_route.has("from_entrance"):
		return false
	return show_entrance(current_route.path, RrkEntranceRules.Arrival.SKILL_SITE, RrkEntranceRules.Arrival.SKILL_SITE, true)

func show_intro(start_stage: int) -> bool:
	if not RrkIntroStages.has_stage(start_stage):
		return false
	_request(_enter_route.bind({"name": "intro", "path": 0, "stage": start_stage}, false))
	return true

func _can_show(screen_name: String, path: int) -> bool:
	return is_known_screen(screen_name) and (not PATH_SCREENS.has(screen_name) or RrkProgress.valid_path(path))

func go_back() -> void:
	if not flow.overlays().is_empty():
		close_overlay()
	elif return_from_learn() or return_from_site():
		return
	elif _history.is_empty():
		leave_game()
	else:
		var previous = _history.pop_back()
		_request(_enter_route.bind(previous, false))

func _enter_route(route: Dictionary, remember: bool = true) -> void:
	if _shut_down or _leaving:
		return
	if OVERLAY_SCREENS.has(route.name):
		if route.name == "quit_box" and flow.top_screen() is RrkQuitScreen:
			return
		flow.push_overlay(_build_overlay(route))
		return
	if remember and not current_route.is_empty():
		_history.append(current_route)
	current_route = route
	flow.goto(_build_screen(route))

func _build_screen(route: Dictionary) -> RrkScreen:
	if route.name == "intro":
		var intro: RrkIntroScreen = IntroScreen.new()
		intro.module = self
		intro.start_stage = route.get("stage", RrkIntroStages.FIRST_STAGE)
		return intro
	if route.name == "sign_in":
		var sign_in_screen: RrkSignInScreen = SignInScreen.new()
		sign_in_screen.module = self
		return sign_in_screen
	if route.name == "practice":
		var practice_screen: RrkPracticeScreen = PracticeScreen.new()
		practice_screen.module = self
		return practice_screen
	if route.name == "campsite":
		var campsite_screen: RrkCampsiteScreen = CampsiteScreen.new()
		campsite_screen.module = self
		campsite_screen.mode = route.path
		return campsite_screen
	if route.name == "owl_ride":
		var owl_ride: RrkOwlRideScreen = OwlRideScreen.new()
		owl_ride.module = self
		owl_ride.path = route.path
		return owl_ride
	if route.name == "progress":
		var progress_screen: RrkProgressScreen = ProgressScreen.new()
		progress_screen.module = self
		return progress_screen
	if route.name == "dance_hall":
		var dance_hall: RrkDanceHallScreen = DanceHallScreen.new()
		dance_hall.module = self
		return dance_hall
	if route.name == "closing":
		var closing: RrkClosingScreen = ClosingScreen.new()
		closing.module = self
		return closing
	if route.name == "trail":
		var trail: RrkTrailScreen = TrailScreen.new()
		trail.module = self
		trail.path = route.path
		return trail
	if route.name == "gateway":
		var gateway: RrkGatewayScreen = GatewayScreen.new()
		gateway.module = self
		gateway.path = route.path
		return gateway
	if route.name == "entrance":
		var entrance: RrkEntranceScreen = EntranceScreen.new()
		entrance.module = self
		entrance.path = route.path
		entrance.arrival = route.get("arrival", RrkEntranceRules.Arrival.GATEWAY)
		entrance.saved_arrival = route.get("saved_arrival", RrkEntranceRules.Arrival.GATEWAY)
		entrance.host_present = route.get("host_present", true)
		return entrance
	if route.name == "play_and_learn" and route.path == RrkAssets.PathNumber.ONE:
		var camp_clock: RrkCampClockScreen = CampClockScreen.new()
		camp_clock.module = self
		camp_clock.path = route.path
		return camp_clock
	if route.name == "play_and_learn" and route.path == RrkAssets.PathNumber.TWO:
		var action_reaction: RrkActionReactionScreen = ActionReactionScreen.new()
		action_reaction.module = self
		action_reaction.path = route.path
		return action_reaction
	if route.name == "play_and_learn" and route.path == RrkAssets.PathNumber.THREE:
		var scrapbook: RrkSeasonsScrapbookScreen = SeasonsScrapbookScreen.new()
		scrapbook.module = self
		scrapbook.path = route.path
		return scrapbook
	if route.name == "play_and_learn" and route.path == RrkAssets.PathNumber.FOUR:
		var painting: RrkPlayfulPaintingScreen = PlayfulPaintingScreen.new()
		painting.module = self
		painting.path = route.path
		return painting
	if route.name == "play_and_learn" and route.path == RrkAssets.PathNumber.FIVE:
		var camp_library: RrkCampLibraryScreen = CampLibraryScreen.new()
		camp_library.module = self
		camp_library.path = route.path
		return camp_library
	if route.name == "skill_site" and route.path == RrkAssets.PathNumber.ONE:
		var canoe_match: RrkCanoeMatchScreen = CanoeMatchScreen.new()
		canoe_match.module = self
		canoe_match.path = route.path
		return canoe_match
	if route.name == "skill_site" and route.path == RrkAssets.PathNumber.TWO:
		var diner_lineup: RrkDinerLineupScreen = DinerLineupScreen.new()
		diner_lineup.module = self
		diner_lineup.path = route.path
		return diner_lineup
	if route.name == "skill_site" and route.path == RrkAssets.PathNumber.THREE:
		var number_lumber: RrkNumberLumberScreen = NumberLumberScreen.new()
		number_lumber.module = self
		number_lumber.path = route.path
		return number_lumber
	if route.name == "skill_site" and route.path == RrkAssets.PathNumber.FOUR:
		var get_your_bearings: RrkGetYourBearingsScreen = GetYourBearingsScreen.new()
		get_your_bearings.module = self
		get_your_bearings.path = route.path
		return get_your_bearings
	if route.name == "skill_site" and route.path == RrkAssets.PathNumber.FIVE:
		var counting_lake: RrkCountingLakeScreen = CountingLakeScreen.new()
		counting_lake.module = self
		counting_lake.path = route.path
		return counting_lake
	var diner_cut: RrkDinerCutScreen = DinerCutScreen.new()
	diner_cut.module = self
	diner_cut.path = route.path
	return diner_cut

func _build_overlay(route: Dictionary) -> RrkScreen:
	var dialog: RrkScreen = null
	match route.name:
		"sign_in_remove":
			dialog = SignInRemoveScreen.new()
		"sign_in_replay":
			dialog = SignInReplayScreen.new()
		"supplies_list":
			dialog = SuppliesListScreen.new()
		"pop":
			dialog = PopScreen.new()
		"quit_box":
			dialog = QuitScreen.new()
		"level_set":
			dialog = LevelSetScreen.new()
			dialog.path = route.path
		_:
			dialog = SpikeSpeedScreen.new()
	dialog.module = self
	return dialog

func _load_cursors() -> void:
	cursors = host.use_cursors()
	cursors.set_palette(host.pack.palette_bytes(RrkAssets.CAMP_COMMON_PALETTE))
	for ii in RrkAssets.CAMP_COMMON_CURSOR_COUNT:
		var key = RrkAssets.common_cursor(ii)
		var description = JSON.parse_string(host.pack.read_entry(TlcPack.resource_entry(RrkCursors.KIND, key, ".json")).get_string_from_utf8())
		var image = Image.new()
		if description is Dictionary and image.load_png_from_buffer(host.pack.read_entry(TlcPack.resource_entry(RrkCursors.KIND, key, ".png"))) == OK:
			RrkCursors.add_to(cursors, RrkAssets.CURSOR_NAMES[ii], RrkSheetLoader.convert_description(description), image)
	cursors.set_cursor(RrkAssets.CURSOR_ARROW)

func _save_state() -> void:
	if session != null:
		session.save()
