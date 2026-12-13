class_name Rr3Module
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rr3/screen/rr3_placeholder_screen.gd")
const PRINTING_PRESS = "printing_press"
const SOUND_BANKS_ENTRY = "data/sound_banks.json"

var session: Rr3Session = null
var _words: Rr3Words = null
var dissolve: Rr3Dissolve = null
var _sound_banks: Dictionary = {}

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr3Assets.MAIN_MENU_BACKGROUND, Rr3Assets.MAIN_MENU_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func start(game_host: TlcGameHost) -> void:
	session = Rr3Session.load_from(game_host.save_directory)
	start_shell(game_host)
	apply_sound_settings()
	dissolve = Rr3Dissolve.create(stage, host.clock)
	_enter_screen(_opening.bind(Rr3Assets.OpeningSegment.LOGO))

func handle_back() -> bool:
	var screen = flow.base_screen()
	if not flow.overlays().is_empty() or not screen is Rr3Screen or not screen.asks_on_back():
		return false
	screen.ask_to_leave()
	return true

func show_opening(segment: Rr3Assets.OpeningSegment, dissolve_out: bool = true) -> void:
	change_screen(_opening.bind(segment), dissolve_out)

func finish_opening(dissolve_out: bool = true) -> void:
	change_screen(func():
		host.use_music_player().stop()
		return _sign_in_screen(), dissolve_out)

func open_quit_question() -> void:
	open_dialog(ui_text(Rr3Assets.UI_QUIT_PROMPT), [Rr3QuestionDialog.YES, Rr3QuestionDialog.NO], Rr3QuestionDialog.NO, func(button_name):
		if button_name == Rr3QuestionDialog.YES:
			leave_game())

func ask_to_exit(on_stay: Callable = Callable()) -> void:
	open_question(Rr3Assets.UI_SAVE_AND_EXIT, leave_game, on_stay)

func open_question(string_name: String, on_yes: Callable, on_stay: Callable = Callable()) -> void:
	var message = ui_text(string_name + Rr3Assets.UI_TITLE_SUFFIX) + "\n\n" + ui_text(string_name + Rr3Assets.UI_BODY_SUFFIX)
	var buttons = [Rr3QuestionDialog.YES, Rr3QuestionDialog.NO, Rr3QuestionDialog.CANCEL]
	open_dialog(message, buttons, Rr3QuestionDialog.CANCEL, func(button_name):
		if button_name == Rr3QuestionDialog.YES:
			on_yes.call()
		elif on_stay.is_valid():
			on_stay.call())

func open_message(string_name: String) -> void:
	open_dialog(ui_text(string_name), [Rr3QuestionDialog.OK], Rr3QuestionDialog.OK, Callable())

func open_dialog(message: String, buttons: Array, cancel_button: String, on_answer: Callable) -> void:
	var dialog = Rr3QuestionDialog.create(host.pack, stage.palette_key, message, buttons, cancel_button)
	if on_answer.is_valid():
		dialog.answered.connect(on_answer)
	dialog.close_requested.connect(close_overlay)
	flow.push_overlay(dialog)

func ui_text(string_name: String) -> String:
	var strings: Dictionary = host.pack.tables().get(Rr3Assets.TABLE_UI_STRINGS, {})
	return strings.get(string_name, "").replace("\r\n", "\n").replace("\r", "\n").strip_edges()

func bank_sound(bank_key: String, entry: int) -> String:
	if _sound_banks.is_empty():
		_sound_banks = JSON.parse_string(host.pack.read_entry(SOUND_BANKS_ENTRY).get_string_from_utf8())
	var sound_ids = _sound_banks.get(bank_key, [])
	if entry < 0 or entry >= sound_ids.size():
		return ""
	return Rr3Assets.SOUND_EFFECT_CONTAINER + ":" + str(int(sound_ids[entry]))

func change_screen(factory: Callable, dissolve_out: bool = true) -> void:
	_request(func():
		if dissolve_out:
			dissolve.cover(_enter_screen.bind(factory))
		else:
			_enter_screen(factory))

func words() -> Rr3Words:
	if _words == null:
		_words = Rr3Words.from_pack(host.pack)
	return _words

func sign_in(profile_name: String) -> bool:
	if not session.set_active_profile(profile_name):
		return false
	session.save()
	return true

func apply_sound_settings() -> void:
	var muted = not session.sound_enabled()
	host.sound.set_category_muted(TlcSoundChannel.Category.SPEECH, muted)
	host.sound.set_category_muted(TlcSoundChannel.Category.EFFECT, muted)
	host.use_music_player().set_muted(muted)

func level(activity: String) -> int:
	return session.level(session.active_profile, activity)

func show_sign_in() -> void:
	change_screen(_sign_in_screen)

func show_main_menu() -> void:
	change_screen(_placeholder.bind(true))

func show_activity(activity: String) -> void:
	if activity != PRINTING_PRESS and not Rr3Session.ACTIVITIES.has(activity):
		return
	change_screen(_placeholder.bind(false))

func _enter_screen(factory: Callable) -> void:
	if _shut_down or _leaving:
		return
	dissolve.reveal()
	flow.goto(factory.call())

func _opening(segment: Rr3Assets.OpeningSegment) -> Rr3Screen:
	var screen: Rr3OpeningScreen = Rr3TitleScreen.new() if segment == Rr3Assets.OpeningSegment.TITLES else Rr3OpeningScreen.new()
	screen.module = self
	screen.segment = segment
	return screen

func _sign_in_screen() -> Rr3Screen:
	var screen = Rr3SignInScreen.new()
	screen.module = self
	return screen

func _placeholder(leaves_game: bool) -> Rr3Screen:
	var screen = PlaceholderScreen.new()
	screen.module = self
	screen.leaves_game = leaves_game
	return screen

func _save_state() -> void:
	if session != null:
		session.save()
