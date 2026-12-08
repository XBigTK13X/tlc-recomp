class_name Rr2Module
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rr2/screen/rr2_placeholder_screen.gd")
const BootScreen = preload("res://game/rr2/screen/rr2_boot_screen.gd")
const TitlePresentsScreen = preload("res://game/rr2/screen/rr2_title_presents_screen.gd")
const TitleStationScreen = preload("res://game/rr2/screen/rr2_title_station_screen.gd")
const SignInScreen = preload("res://game/rr2/screen/sign_in_screen.gd")
const MainMenuScreen = preload("res://game/rr2/screen/rr2_main_menu_screen.gd")
const TrainRideScreen = preload("res://game/rr2/screen/rr2_train_ride_screen.gd")
const WordMineScreen = preload("res://game/rr2/word_mine/word_mine_screen.gd")
const VowelPondScreen = preload("res://game/rr2/vowel_pond/vowel_pond_screen.gd")
const MatchIntroScreen = preload("res://game/rr2/match/match_intro_screen.gd")
const MatchScreen = preload("res://game/rr2/match/match_screen.gd")
const MessageDialog = preload("res://game/rr2/overlay/rr2_message_dialog.gd")
const QuitDialog = preload("res://game/rr2/overlay/rr2_quit_dialog.gd")
const ControlPanel = preload("res://game/rr2/overlay/rr2_control_panel.gd")
const COPYRIGHT_TABLE = "title_copyright_lines"

var session: Rr2Session = null
var menu_tour_heard = false
var menu_visited = false
var menu_idle_sound_index = 0
var _words: Rr2Words = null

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr2Assets.MAIN_MENU_BACKGROUND, Rr2Assets.MAIN_MENU_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func start(game_host: TlcGameHost) -> void:
	session = Rr2Session.load_from(game_host.save_directory)
	start_shell(game_host)
	flow.goto(_screen(BootScreen))

func show_title_presents() -> void:
	_request(func(): flow.goto(_screen(TitlePresentsScreen)))

func show_title_station() -> void:
	_request(func(): flow.goto(_screen(TitleStationScreen)))

func show_sign_in() -> void:
	_request(func(): flow.goto(_screen(SignInScreen)))

func copyright_lines() -> Array:
	return host.pack.tables().get(COPYRIGHT_TABLE, [])

func words() -> Rr2Words:
	if _words == null:
		_words = Rr2Words.from_pack(host.pack)
	return _words

func sign_in(profile_name: String) -> bool:
	if not session.sign_in(profile_name):
		return false
	session.save()
	apply_sound_settings()
	return true

func apply_sound_settings() -> void:
	host.sound.set_category_muted(TlcSoundChannel.Category.SPEECH, not session.speech_enabled(session.active_profile))
	host.sound.set_category_muted(TlcSoundChannel.Category.EFFECT, not session.sound_enabled(session.active_profile))

func level(activity: String) -> int:
	return session.level(session.active_profile, activity)

func show_main_menu() -> void:
	_request(func(): flow.goto(_screen(MainMenuScreen)))

func show_train_ride(activity: String) -> void:
	if not Rr2Session.ACTIVITIES.has(activity):
		return
	_request(func():
		var ride = _screen(TrainRideScreen)
		ride.activity = activity
		flow.goto(ride))

func open_control_panel(context: String = Rr2PanelBook.HUB_CONTEXT) -> void:
	var panel = ControlPanel.new()
	panel.module = self
	panel.context = context
	flow.push_overlay(panel)

func play_help_on_base_screen() -> void:
	var screen = flow.base_screen()
	if screen != null and screen.has_method("play_help"):
		screen.play_help()

func restart_level_on_base_screen() -> void:
	var screen = flow.base_screen()
	if screen != null and screen.has_method("restart_at_level"):
		screen.restart_at_level()

func show_activity(activity: String) -> void:
	if not Rr2Session.ACTIVITIES.has(activity):
		return
	if activity == Rr2Session.activity_name(Rr2Assets.Activity.WORD_MINE):
		_request(func(): flow.goto(_screen(WordMineScreen)))
		return
	if activity == Rr2Session.activity_name(Rr2Assets.Activity.VOWEL_POND):
		_request(func(): flow.goto(_screen(VowelPondScreen)))
		return
	if activity == Rr2Session.activity_name(Rr2Assets.Activity.MATCH):
		_request(func(): flow.goto(_screen(MatchIntroScreen)))
		return
	_request(func(): flow.goto(_placeholder(activity, show_main_menu)))

func show_match() -> void:
	_request(func(): flow.goto(_screen(MatchScreen)))

func open_message_dialog(message_key: String, has_cancel: bool, on_answer: Callable) -> void:
	var dialog = MessageDialog.new()
	dialog.message_key = message_key
	dialog.has_cancel = has_cancel
	dialog.answered.connect(on_answer)
	dialog.close_requested.connect(close_overlay)
	flow.push_overlay(dialog)

func open_quit_dialog(uses_sign_in_art: bool = false) -> void:
	var dialog = QuitDialog.new()
	dialog.uses_sign_in_art = uses_sign_in_art
	dialog.close_requested.connect(close_overlay)
	dialog.leave_requested.connect(leave_game)
	flow.push_overlay(dialog)

func _screen(screen_script: GDScript) -> Rr2Screen:
	var screen: Rr2Screen = screen_script.new()
	screen.module = self
	return screen

func _placeholder(activity: String, on_leave: Callable) -> TlcScreen:
	var screen = PlaceholderScreen.new()
	screen.activity = activity
	screen.on_leave = on_leave
	return screen

func _save_state() -> void:
	if session != null:
		session.save()
