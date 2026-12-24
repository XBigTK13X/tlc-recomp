class_name RrfModule
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rrf/screen/rrf_placeholder_screen.gd")
const OpeningScreen = preload("res://game/rrf/screen/rrf_opening_screen.gd")
const SignInScreen = preload("res://game/rrf/screen/rrf_sign_in_screen.gd")
const HubScreen = preload("res://game/rrf/screen/rrf_hub_screen.gd")
const TravelScreen = preload("res://game/rrf/travel/rrf_travel_screen.gd")
const HourMovie = preload("res://game/rrf/travel/rrf_hour_movie.gd")
const QuestionBox = preload("res://game/rrf/overlay/rrf_question_box.gd")
const ProgressClockScreen = preload("res://game/rrf/travel/rrf_progress_clock_screen.gd")
const ProgressPicture = preload("res://game/rrf/overlay/rrf_progress_picture.gd")
const OptionsBoard = preload("res://game/rrf/overlay/rrf_options_board.gd")
const InsideScreen = preload("res://game/rrf/place/rrf_inside_screen.gd")
const InsideTreehouse = preload("res://game/rrf/place/rrf_inside_treehouse.gd")
const InsideStore = preload("res://game/rrf/place/rrf_inside_store.gd")
const InsideWorkshop = preload("res://game/rrf/place/rrf_inside_workshop.gd")
const InsideStudio = preload("res://game/rrf/place/rrf_inside_studio.gd")
const OutsideScreen = preload("res://game/rrf/place/rrf_outside_screen.gd")
const PictureSpellingPlace = preload("res://game/rrf/picture_spelling/rrf_picture_spelling_place.gd")
const WeekDaysPlace = preload("res://game/rrf/week_days/rrf_week_days_place.gd")
const AnimalMapPlace = preload("res://game/rrf/animal_map/rrf_animal_map_place.gd")
const FeelingsPlace = preload("res://game/rrf/feelings/rrf_feelings_place.gd")
const MissingWordsScreen = preload("res://game/rrf/missing_words/rrf_missing_words_screen.gd")
const WordBlendsScreen = preload("res://game/rrf/word_blends/rrf_word_blends_screen.gd")
const WordProblemsScreen = preload("res://game/rrf/word_problems/rrf_word_problems_screen.gd")
const MissingNotesScreen = preload("res://game/rrf/missing_notes/rrf_missing_notes_screen.gd")
const PicturePaintingScreen = preload("res://game/rrf/picture_painting/rrf_picture_painting_screen.gd")
const AnimalRiddlesScreen = preload("res://game/rrf/animal_riddles/rrf_animal_riddles_screen.gd")
const BoardMeasureScreen = preload("res://game/rrf/board_measure/rrf_board_measure_screen.gd")
const CoinCounterScreen = preload("res://game/rrf/coin_counter/rrf_coin_counter_screen.gd")
const FinaleScreen = preload("res://game/rrf/finale/rrf_finale_screen.gd")

const FIRST_SCREEN = "opening"
const BASE_SCREENS = ["opening", "sign_in", "hub", "travel", "progress_clock", "picture_spelling", "treehouse", "missing_words", "word_blends", "week_days", "store", "word_problems", "coin_counter", "animal_map", "workshop", "animal_riddles", "board_measure", "feelings", "studio", "missing_notes", "picture_painting", "finale"]
const OVERLAY_SCREENS = ["remove_name", "sign_in_notice", "yes_no", "progress_picture", "hour_movie", "options"]
const CURSOR_ENTRY = "cursors/"
const TRAVEL_SCREEN = "travel"
const FINALE_SCREEN = "finale"
const QUESTION_SCREEN = "yes_no"

var session: RrfSession = null
var cursors: TlcCursors = null
var random_pick = RrfRandomPick.new()
var current_screen = ""
var previous_screen = ""
var trip: RrfTrip = null
var arrived_by_trip = false
var painting_slot = 0
var saw_empty_painting = false
var _carried_music = TlcSoundPool.NO_HANDLE
var _words: RrfWords = null
var _clips: RrfClipLibrary = null
var _history: Array = []
var _finished_leaving = false

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(RrfAssets.PLACEHOLDER_BACKGROUND, RrfAssets.PLACEHOLDER_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

static func screen_names() -> Array:
	return BASE_SCREENS + OVERLAY_SCREENS

func native_size() -> Vector2i:
	return RrfAssets.NATIVE_SIZE

func start(game_host: TlcGameHost) -> void:
	session = RrfSession.load_from(game_host.save_directory, RrfWords.from_pack(game_host.pack).progress_clock())
	start_shell(game_host)
	stage.newer_underneath_on_equal_layer = true
	stage.draws_cels_past_edges = true
	cursors = game_host.use_cursors()
	_load_cursors()
	_enter_route(FIRST_SCREEN)

func shutdown() -> void:
	_finish_leaving_once()
	super()
	if cursors != null:
		cursors.restore()

func handle_back() -> bool:
	var top = flow.top_screen() if flow != null else null
	if top != null and top.has_method("handle_back"):
		top.handle_back()
	elif top != null and flow.overlays().has(top):
		close_overlay()
	else:
		follow_back(current_screen)
	return true

func follow_back(screen_name: String) -> void:
	var action = RrfLeaveRules.back_action(screen_name)
	match action.kind:
		RrfLeaveRules.BackAction.ASK, RrfLeaveRules.BackAction.SCREEN:
			ask_to_leave()
		RrfLeaveRules.BackAction.CLOSE:
			close_overlay()
		RrfLeaveRules.BackAction.ROUTE:
			_leave_for(screen_name, action.target)

func ask_to_leave() -> void:
	show_screen(QUESTION_SCREEN)

func is_asking() -> bool:
	return flow.overlays().any(func(screen): return screen is RrfQuestionBox and screen.asks_to_leave)

func words() -> RrfWords:
	if _words == null:
		_words = RrfWords.from_pack(host.pack)
	return _words

func clips() -> RrfClipLibrary:
	if _clips == null:
		_clips = RrfClipLibrary.from_pack(host.pack)
	return _clips

func show_screen(screen_name: String) -> bool:
	if not screen_names().has(screen_name):
		return false
	_request(_enter_route.bind(screen_name))
	return true

func replace_screen(screen_name: String) -> bool:
	if not screen_names().has(screen_name):
		return false
	_request(_enter_route.bind(screen_name, false))
	return true

func go_back() -> void:
	if _history.is_empty():
		leave_game()
		return
	_request(func(): _enter_route(_history.pop_back(), false))

func close_overlay_and_resume() -> void:
	close_overlay(func(): flow.top_screen().resumed_from_overlay())

func travel_to(place: String, music_handle: int = TlcSoundPool.NO_HANDLE) -> void:
	_start_trip(RrfTrip.outbound(_travel_table(), place), place, music_handle)

func travel_inside(place: String) -> void:
	_start_trip(RrfTrip.inside(_travel_table(), place), place)

func travel_home(place: String, from_first_screen: bool) -> void:
	_start_trip(RrfTrip.homeward(_travel_table(), place, from_first_screen), RrfTrip.HUB_SCREEN)

func finish_trip(music_handle: int) -> void:
	_carried_music = music_handle
	_request(_enter_route.bind(trip.destination, false))

func take_carried_music() -> int:
	var handle = _carried_music
	_carried_music = TlcSoundPool.NO_HANDLE
	return handle

func place_of(screen_name: String) -> String:
	for place in RrfAssets.HUB_PLACE_SCREENS:
		if RrfAssets.HUB_PLACE_SCREENS[place].has(screen_name):
			return place
	return ""

func play_hour_movie(done: Callable) -> void:
	var due = session.due_hour()
	if due == 0:
		_after_hour_movie(done)
		return
	var movie = HourMovie.new()
	movie.module = self
	movie.hour = due
	movie.done = done
	_request(flow.push_overlay.bind(movie))

func finish_hour_movie(hour: int, done: Callable) -> void:
	session.mark_hour_shown(hour)
	close_overlay(func():
		flow.top_screen().restart_idle()
		cursors.show_cursor()
		_after_hour_movie(done))

func _after_hour_movie(done: Callable) -> void:
	if session.is_finished():
		replace_screen(FINALE_SCREEN)
	else:
		done.call()

func _leave_for(screen_name: String, target: String) -> void:
	var place = place_of(screen_name)
	if target == RrfLeaveRules.HUB_SCREEN and place != "":
		travel_home(place, screen_name == RrfAssets.PLACE_OUTSIDE_SCREENS[place])
	else:
		show_screen(target)

func _finish_leaving_once() -> void:
	if _finished_leaving or flow == null:
		return
	var screen = flow.base_screen() as RrfScreen
	if screen == null:
		return
	_finished_leaving = true
	screen.finish_leaving(true)

func _travel_table() -> Dictionary:
	return words().table(RrfAssets.TABLE_TRAVEL)

func _start_trip(next_trip: RrfTrip, screen_without_trip: String, music_handle: int = TlcSoundPool.NO_HANDLE) -> void:
	if next_trip == null:
		show_screen(screen_without_trip)
		return
	trip = next_trip
	_carried_music = music_handle
	show_screen(TRAVEL_SCREEN)

func _enter_route(screen_name: String, remember: bool = true) -> void:
	if _shut_down or _leaving:
		return
	if OVERLAY_SCREENS.has(screen_name):
		if screen_name != QUESTION_SCREEN or not is_asking():
			flow.push_overlay(_build_overlay(screen_name))
		return
	var from_trip = current_screen == TRAVEL_SCREEN and trip != null
	if remember and current_screen != "" and current_screen != TRAVEL_SCREEN:
		_history.append(current_screen)
	previous_screen = trip.origin if from_trip else current_screen
	arrived_by_trip = from_trip
	if from_trip:
		trip = null
	current_screen = screen_name
	cursors.show_cursor()
	cursors.set_cursor(str(RrfAssets.CursorNumber.ARROW))
	flow.goto(_build_screen(screen_name))

func _build_screen(screen_name: String) -> RrfScreen:
	if screen_name == "opening":
		var opening = OpeningScreen.new()
		opening.module = self
		return opening
	if screen_name == "sign_in":
		var sign_in = SignInScreen.new()
		sign_in.module = self
		return sign_in
	if screen_name == "hub":
		var hub = HubScreen.new()
		hub.module = self
		return hub
	if screen_name == "picture_spelling":
		var picture_spelling = OutsideScreen.new()
		picture_spelling.module = self
		picture_spelling.place_config = PictureSpellingPlace.new()
		return picture_spelling
	if screen_name == "week_days":
		var week_days = OutsideScreen.new()
		week_days.module = self
		week_days.place_config = WeekDaysPlace.new()
		return week_days
	if screen_name == "animal_map":
		var animal_map = OutsideScreen.new()
		animal_map.module = self
		animal_map.place_config = AnimalMapPlace.new()
		return animal_map
	if screen_name == "feelings":
		var feelings = OutsideScreen.new()
		feelings.module = self
		feelings.place_config = FeelingsPlace.new()
		return feelings
	if screen_name == "treehouse":
		var treehouse = InsideScreen.new()
		treehouse.module = self
		treehouse.place_config = InsideTreehouse.new()
		return treehouse
	if screen_name == "store":
		var store = InsideScreen.new()
		store.module = self
		store.place_config = InsideStore.new()
		return store
	if screen_name == "workshop":
		var workshop = InsideScreen.new()
		workshop.module = self
		workshop.place_config = InsideWorkshop.new()
		return workshop
	if screen_name == "studio":
		var studio = InsideScreen.new()
		studio.module = self
		studio.place_config = InsideStudio.new()
		return studio
	if screen_name == "missing_notes":
		var missing_notes = MissingNotesScreen.new()
		missing_notes.module = self
		return missing_notes
	if screen_name == "picture_painting":
		var picture_painting = PicturePaintingScreen.new()
		picture_painting.module = self
		return picture_painting
	if screen_name == "missing_words":
		var missing_words = MissingWordsScreen.new()
		missing_words.module = self
		return missing_words
	if screen_name == "word_blends":
		var word_blends = WordBlendsScreen.new()
		word_blends.module = self
		return word_blends
	if screen_name == "animal_riddles":
		var animal_riddles = AnimalRiddlesScreen.new()
		animal_riddles.module = self
		return animal_riddles
	if screen_name == "board_measure":
		var board_measure = BoardMeasureScreen.new()
		board_measure.module = self
		return board_measure
	if screen_name == "word_problems":
		var word_problems = WordProblemsScreen.new()
		word_problems.module = self
		return word_problems
	if screen_name == "coin_counter":
		var coin_counter = CoinCounterScreen.new()
		coin_counter.module = self
		return coin_counter
	if screen_name == FINALE_SCREEN:
		var finale = FinaleScreen.new()
		finale.module = self
		return finale
	if screen_name == "progress_clock":
		var progress_clock = ProgressClockScreen.new()
		progress_clock.module = self
		return progress_clock
	if screen_name == TRAVEL_SCREEN and trip != null:
		var travel = TravelScreen.new()
		travel.module = self
		travel.trip = trip
		return travel
	return _placeholder(screen_name, false)

func _build_overlay(screen_name: String) -> RrfScreen:
	if screen_name == "progress_picture":
		var picture = ProgressPicture.new()
		picture.module = self
		return picture
	if screen_name == "options":
		var options = OptionsBoard.new()
		options.module = self
		return options
	var box: RrfQuestionBox = null
	match screen_name:
		QUESTION_SCREEN:
			box = QuestionBox.yes_no()
		"remove_name":
			box = QuestionBox.remove_name(words().ui_string(RrfAssets.UI_REMOVE_NAME_QUESTION), _name_to_remove())
		"sign_in_notice":
			box = QuestionBox.roster_full(words().ui_string(RrfAssets.UI_PLAYER_LIST_FULL))
		_:
			return _placeholder(screen_name, true)
	box.module = self
	box.answered.connect(_on_box_answered.bind(screen_name))
	return box

func _name_to_remove() -> String:
	var sign_in = flow.base_screen() as RrfSignInScreen
	return sign_in.roster.selected_name() if sign_in != null else ""

func _on_box_answered(accepted: bool, screen_name: String) -> void:
	if screen_name != QUESTION_SCREEN:
		close_overlay(func():
			var below = flow.top_screen()
			if below.has_method("box_answered"):
				below.box_answered(screen_name, accepted))
	elif accepted:
		var below = flow.base_screen() as RrfScreen
		if below != null and below.take_farewell():
			close_overlay()
		else:
			leave_game()
	else:
		close_overlay_and_resume()

func _placeholder(screen_name: String, overlay: bool) -> RrfScreen:
	var screen: RrfPlaceholderScreen = PlaceholderScreen.new()
	screen.module = self
	screen.screen_name = screen_name
	screen.is_overlay = overlay
	return screen

func _load_cursors() -> void:
	for cursor_number in range(RrfAssets.CURSOR_NUMBER_FIRST, RrfAssets.CURSOR_NUMBER_LAST + 1):
		var entry = CURSOR_ENTRY + RrfAssets.cursor_key(cursor_number)
		var image = Image.new()
		if not host.pack.has_entry(entry + ".png") or image.load_png_from_buffer(host.pack.read_entry(entry + ".png")) != OK:
			continue
		var description = JSON.parse_string(host.pack.read_entry(entry + ".json").get_string_from_utf8())
		var hot_spot = Vector2i(int(description.hot_spot[0]), int(description.hot_spot[1]))
		cursors.add_cursor(str(cursor_number), image, Rect2i(Vector2i.ZERO, image.get_size()), hot_spot)

func _save_state() -> void:
	_finish_leaving_once()
	if session != null and session.has_active():
		session.save()
