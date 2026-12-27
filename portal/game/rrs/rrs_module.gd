class_name RrsModule
extends TlcShellModule

const OpeningScreen = preload("res://game/rrs/screen/rrs_opening_screen.gd")
const SignInScreen = preload("res://game/rrs/screen/rrs_sign_in_screen.gd")
const TransitionScreen = preload("res://game/rrs/screen/rrs_transition_screen.gd")
const WorldScreen = preload("res://game/rrs/screen/rrs_world_screen.gd")

const MirrorScreen = preload("res://game/rrs/mirror/rrs_mirror_screen.gd")
const MirrorHallScreen = preload("res://game/rrs/mirror/rrs_mirror_hall_screen.gd")
const RunwayScreen = preload("res://game/rrs/runway/rrs_runway_screen.gd")
const ScienceScreen = preload("res://game/rrs/science/rrs_science_screen.gd")
const JournalScreen = preload("res://game/rrs/journal/rrs_journal_screen.gd")
const EmailScreen = preload("res://game/rrs/email/rrs_email_screen.gd")

const ActivityRoomScreen = preload("res://game/rrs/world/rrs_activity_room_screen.gd")
const RunwayEntranceScreen = preload("res://game/rrs/runway/rrs_runway_entrance_screen.gd")
const SkillwayEntranceScreen = preload("res://game/rrs/skillway/rrs_skillway_entrance_screen.gd")
const TowerRoomScreen = preload("res://game/rrs/world/rrs_tower_room_screen.gd")
const MovieScreen = preload("res://game/rrs/closing/rrs_movie_screen.gd")
const ClosingRoomScreen = preload("res://game/rrs/closing/rrs_closing_room_screen.gd")

const BezelScreen = preload("res://game/rrs/overlay/rrs_bezel.gd")
const OptionsScreen = preload("res://game/rrs/overlay/rrs_options.gd")
const ProgressScreen = preload("res://game/rrs/screen/rrs_progress_screen.gd")
const QuitQuestion = preload("res://game/rrs/overlay/rrs_quit_question.gd")
const SkillwayScreen = preload("res://game/rrs/skillway/rrs_skillway_screen.gd")

const FIRST_SCREEN = "opening"
const BEZEL_OVERLAY = "bezel"
const OPTIONS_OVERLAY = "options"
const PROGRESS_SCREEN = "progress"
const SKILLWAY_SCREEN = "skillway"
const MIRROR_SCREEN = "mirror"
const MIRROR_HALL_SCREEN = "mirror_hall"
const RUNWAY_SCREEN = "runway"
const SCIENCE_SCREEN = "science"
const JOURNAL_SCREEN = "journal"
const EMAIL_SCREEN = "email"
const SONG_SCREEN = "song"
const CLOSING_SCREEN = "closing"
const CLOSING_ROOM_SCREEN = "closing_room"
const BEZEL_SCREENS = ["world", "activity_room", "tower_room", "mirror_hall", "runway_entrance", "skillway_entrance", "skillway"]
const NO_OPTIONS_SCREENS = ["opening", "sign_in", "transition", "runway", "song", "closing", "closing_room"]
const TEXTS_ENTRY = "data/texts.json"
const SIGN_IN_SCREEN = "sign_in"
const QUIT_SCREEN = "quit_question"
const WORLD_SCREEN = "world"
const REMOVE_SCREEN = "sign_in_remove"
const FULL_SCREEN_NOTICE = "sign_in_full"
const TRANSITION_SCREEN = "transition"
const REMOVE_YES = "yes"
const REMOVE_NO = "no"
const NOTICE_OK = "ok"
const DIALOG_TEXT_INK = 0
const BASE_SCREENS = ["opening", "sign_in", "transition", "world", "song", "closing", "tower_room", "runway_entrance", "skillway_entrance", "activity_room", "progress", "skillway", "mirror_hall", "mirror", "runway", "science", "journal", "email", "closing_room"]
const OVERLAY_SCREENS = ["sign_in_remove", "sign_in_full", "bezel", "options", "quit_question"]
const COMPOSITIONS_ENTRY = "data/compositions.json"
const LIPS_ENTRY = "data/lips.json"
const CURSOR_ENTRY = "cursors/EXE/1128"
const VOICE_COUNT = 16

var session: RrsSession = null
var cursors: TlcCursors = null
var current_route: Dictionary = {}
var sound_handles: Dictionary = {}
var bezel_button: RrsBezelButton = null
var _texts: Dictionary = {}
var _words: RrsWords = null
var _compositions: Dictionary = {}
var _lips: Dictionary = {}
var _history: Array = []

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(RrsAssets.SIGN_IN_BACKGROUND, RrsAssets.SIGN_IN_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

static func screen_names() -> Array:
	return BASE_SCREENS + OVERLAY_SCREENS

static func is_known_screen(screen_name: String) -> bool:
	return BASE_SCREENS.has(screen_name) or OVERLAY_SCREENS.has(screen_name)

func native_size() -> Vector2i:
	return RrsAssets.NATIVE_SIZE

func start(game_host: TlcGameHost) -> void:
	start_shell(game_host)
	session = RrsSession.load_from(game_host.save_directory, words())
	game_host.use_sound_pool().set_voice_count(VOICE_COUNT)
	_load_cursor()
	bezel_button = RrsBezelButton.create(self)
	_enter_route({"name": FIRST_SCREEN, "argument": 0})

func shutdown() -> void:
	super()
	if cursors != null:
		cursors.restore()

func handle_back() -> bool:
	var top = flow.top_screen() if flow != null else null
	if top != null and top.has_method("handle_back"):
		top.handle_back()
		return true
	go_back()
	return true

func words() -> RrsWords:
	if _words == null:
		_words = RrsWords.from_pack(host.pack)
	return _words

func lips(lips_key: String) -> Array:
	if _lips.is_empty():
		var parsed = JSON.parse_string(host.pack.read_entry(LIPS_ENTRY).get_string_from_utf8())
		if parsed is Dictionary:
			_lips = parsed
	if not _lips.has(lips_key):
		push_error("RrsModule: no lips " + lips_key)
		return []
	return _lips[lips_key]

func composition_keys(prefix: String) -> Array:
	return _composition_documents().keys().filter(func(key): return key.begins_with(prefix))

func composition(composition_key: String) -> RrsComposition:
	_composition_documents()
	if not _compositions.has(composition_key):
		push_error("RrsModule: no composition " + composition_key)
		return null
	return RrsComposition.from_document(composition_key, _compositions[composition_key])

func _composition_documents() -> Dictionary:
	if _compositions.is_empty():
		var parsed = JSON.parse_string(host.pack.read_entry(COMPOSITIONS_ENTRY).get_string_from_utf8())
		if parsed is Dictionary:
			_compositions = parsed
	return _compositions

func text_layout(text_key: String) -> Dictionary:
	if _texts.is_empty():
		var parsed = JSON.parse_string(host.pack.read_entry(TEXTS_ENTRY).get_string_from_utf8())
		if parsed is Dictionary:
			_texts = parsed
	if not _texts.has(text_key):
		push_error("RrsModule: no text " + text_key)
		return {}
	return _texts[text_key]

func toggle_music() -> void:
	session.set_music_enabled(not session.music_enabled)
	apply_music()

func apply_music() -> void:
	var player = host.use_music_player()
	player.set_muted(false)
	if session.music_enabled:
		player.resume()
	else:
		player.pause()

func bezel_button_shown() -> bool:
	var top = flow.top_screen()
	if top == null:
		return false
	return top.get_script() == BezelScreen or (top is RrsScreen and top.allows_bezel())

func replace_overlay(screen_name: String) -> void:
	close_overlay(func():
		if screen_name != "":
			_enter_route({"name": screen_name, "argument": 0}))

func open_stop() -> void:
	var stop = session.current_stop()
	travel(str(stop.screen), int(stop.song))

func travel(destination: String, argument: int = 0) -> bool:
	if not BASE_SCREENS.has(destination):
		return false
	var row = _transition_row(destination, argument)
	if row.is_empty():
		return replace_screen(destination, argument)
	_request(_enter_route.bind({"name": TRANSITION_SCREEN, "argument": argument, "destination": destination, "row": row}, false))
	return true

func replace_screen_with_overlay(screen_name: String, argument: int, overlay_name: String) -> bool:
	if not is_known_screen(screen_name) or (overlay_name != "" and not OVERLAY_SCREENS.has(overlay_name)):
		return false
	_request(func():
		_enter_route({"name": screen_name, "argument": argument}, false)
		if overlay_name != "":
			_enter_route({"name": overlay_name, "argument": 0}))
	return true

func show_cursor() -> void:
	if cursors != null:
		cursors.set_cursor(RrsAssets.SHELL_CURSOR)

func show_screen(screen_name: String, argument: int = 0) -> bool:
	if not is_known_screen(screen_name):
		return false
	_request(_enter_route.bind({"name": screen_name, "argument": argument}))
	return true

func replace_screen(screen_name: String, argument: int = 0) -> bool:
	if not is_known_screen(screen_name):
		return false
	_request(_enter_route.bind({"name": screen_name, "argument": argument}, false))
	return true

func go_back() -> void:
	if not flow.overlays().is_empty():
		close_overlay()
	elif _history.is_empty():
		leave_game()
	else:
		_request(_enter_route.bind(_history.pop_back(), false))

func _on_ticked(tick_index: int) -> void:
	super(tick_index)
	if not _shut_down and bezel_button != null:
		bezel_button.refresh()

func _load_cursor() -> void:
	var image = Image.new()
	var description = JSON.parse_string(host.pack.read_entry(CURSOR_ENTRY + ".json").get_string_from_utf8())
	if not description is Dictionary or image.load_png_from_buffer(host.pack.read_entry(CURSOR_ENTRY + ".png")) != OK:
		push_error("RrsModule: the pack has no cursor")
		return
	cursors = host.use_cursors()
	var hot_spot = Vector2i(int(description.hot_spot[0]), int(description.hot_spot[1]))
	cursors.add_cursor(RrsAssets.SHELL_CURSOR, image, Rect2i(Vector2i.ZERO, image.get_size()), hot_spot)

func _enter_route(route: Dictionary, remember: bool = true) -> void:
	if _shut_down or _leaving:
		return
	_save_state()
	if route.name == QUIT_SCREEN and flow.top_screen() is RrsQuitQuestion:
		return
	if OVERLAY_SCREENS.has(route.name):
		flow.push_overlay(_build_screen(route))
		return
	if remember and not current_route.is_empty():
		_history.append(current_route)
	current_route = route
	flow.goto(_build_screen(route))

func _transition_row(destination: String, argument: int) -> Dictionary:
	var table = words().table(RrsAssets.TABLE_TRANSITIONS)
	return TransitionScreen.row_for(table, destination, argument, int(session.record().get("activity", 0)), session.random)

func _transition_screen(route: Dictionary) -> RrsTransitionScreen:
	var transition = TransitionScreen.new()
	transition.module = self
	if route.has("destination"):
		transition.destination = route.destination
		transition.argument = route.argument
		transition.row = route.row
	else:
		var stop = session.current_stop()
		transition.destination = str(stop.screen)
		transition.argument = int(stop.song)
		transition.row = _transition_row(transition.destination, transition.argument)
	return transition

func _build_screen(route: Dictionary) -> TlcScreen:
	if route.name == FIRST_SCREEN:
		var opening = OpeningScreen.new()
		opening.module = self
		return opening
	if route.name == SIGN_IN_SCREEN:
		return _sign_in_screen()
	if route.name == WORLD_SCREEN:
		var world = WorldScreen.new()
		world.module = self
		return world
	if route.name == TRANSITION_SCREEN and session.has_active():
		return _transition_screen(route)
	if route.name == RrsProgress.ENTRY_ACTIVITY_ROOM and session.has_active():
		var activity_room = ActivityRoomScreen.new()
		activity_room.module = self
		return activity_room
	if route.name == RrsProgress.ENTRY_RUNWAY and session.has_active():
		var runway_entrance = RunwayEntranceScreen.new()
		runway_entrance.module = self
		return runway_entrance
	if route.name == RrsProgress.ENTRY_SKILLWAY and session.has_active():
		var skillway_entrance = SkillwayEntranceScreen.new()
		skillway_entrance.module = self
		return skillway_entrance
	if route.name == RrsProgress.SCREEN_TOWER_ROOM and session.has_active():
		var tower_room = TowerRoomScreen.new()
		tower_room.module = self
		return tower_room
	if route.name == BEZEL_OVERLAY:
		var bezel = BezelScreen.new()
		bezel.module = self
		return bezel
	if route.name == OPTIONS_OVERLAY:
		var options = OptionsScreen.new()
		options.module = self
		return options
	if route.name == PROGRESS_SCREEN:
		var progress = ProgressScreen.new()
		progress.module = self
		return progress
	if route.name == SKILLWAY_SCREEN and session.has_active():
		var skillway = SkillwayScreen.new()
		skillway.module = self
		return skillway
	if route.name == MIRROR_SCREEN and session.has_active():
		var mirror = MirrorScreen.new()
		mirror.module = self
		return mirror
	if route.name == MIRROR_HALL_SCREEN and session.has_active():
		var mirror_hall = MirrorHallScreen.new()
		mirror_hall.module = self
		return mirror_hall
	if route.name == RUNWAY_SCREEN and session.has_active():
		var runway = RunwayScreen.new()
		runway.module = self
		return runway
	if route.name == SCIENCE_SCREEN and session.has_active():
		var science = ScienceScreen.new()
		science.module = self
		return science
	if route.name == JOURNAL_SCREEN and session.has_active():
		var journal = JournalScreen.new()
		journal.module = self
		return journal
	if route.name == EMAIL_SCREEN and session.has_active():
		var email = EmailScreen.new()
		email.module = self
		return email
	if (route.name == SONG_SCREEN or route.name == CLOSING_SCREEN) and session.has_active():
		var movie = MovieScreen.new()
		movie.module = self
		movie.closes = route.name == CLOSING_SCREEN
		movie.song_number = route.argument
		return movie
	if route.name == CLOSING_ROOM_SCREEN:
		var closing_room = ClosingRoomScreen.new()
		closing_room.module = self
		return closing_room
	if route.name == QUIT_SCREEN:
		return _quit_question()
	if route.name == REMOVE_SCREEN:
		return _remove_dialog()
	if route.name == FULL_SCREEN_NOTICE:
		return _full_dialog()
	return _sign_in_screen()

func _sign_in_screen() -> RrsSignInScreen:
	var sign_in = SignInScreen.new()
	sign_in.module = self
	return sign_in

func _quit_question() -> RrsQuitQuestion:
	var question = QuitQuestion.new()
	question.module = self
	question.close_requested.connect(close_overlay)
	question.leave_requested.connect(leave_game)
	return question

func _remove_dialog() -> TlcFormDialog:
	var dialog = _dialog(RrsAssets.UI_REMOVE_NAME_TITLE, RrsAssets.UI_REMOVE_NAME_QUESTION)
	dialog.add_button(REMOVE_YES, words().ui_string(RrsAssets.UI_REMOVE_NAME_YES))
	dialog.add_button(REMOVE_NO, words().ui_string(RrsAssets.UI_REMOVE_NAME_NO))
	dialog.default_button = REMOVE_NO
	dialog.cancel_button = REMOVE_NO
	dialog.answered.connect(_on_dialog_answered)
	return dialog

func _full_dialog() -> TlcFormDialog:
	var dialog = _dialog(RrsAssets.UI_LIST_FULL_TITLE, RrsAssets.UI_LIST_FULL_MESSAGE)
	dialog.add_button(NOTICE_OK, words().ui_string(RrsAssets.UI_LIST_FULL_OK))
	dialog.answered.connect(_on_dialog_answered)
	return dialog

func _dialog(title_string: String, message_string: String) -> TlcFormDialog:
	var message = words().ui_string(title_string) + "\n\n" + words().ui_string(message_string)
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(message, DIALOG_TEXT_INK, false, true)]
	return TlcFormDialog.create(TlcDialogStyle.create(host.pack.font(RrsAssets.SHELL_FONT)), runs)

func _on_dialog_answered(button_name: String) -> void:
	close_overlay(func():
		var below = flow.top_screen()
		if button_name == REMOVE_YES and below is RrsSignInScreen:
			below.remove_chosen())

func _save_state() -> void:
	if session != null and session.has_active():
		session.save()
