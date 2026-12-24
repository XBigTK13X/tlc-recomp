extends "res://testing/suites/shell_exit_routes.gd"

const OpeningRoutes = preload("res://testing/suites/rrf_exit_route_opening.gd")
const SignInRoutes = preload("res://testing/suites/rrf_exit_route_sign_in.gd")
const HubRoutes = preload("res://testing/suites/rrf_exit_route_hub.gd")
const TravelRoutes = preload("res://testing/suites/rrf_exit_route_travel_and_clock.gd")
const ProgressClockRoutes = preload("res://testing/suites/rrf_exit_route_progress_clock.gd")
const OptionsRoutes = preload("res://testing/suites/rrf_exit_route_options.gd")
const LeavingRoutes = preload("res://testing/suites/rrf_exit_route_leaving_game.gd")
const TreehouseRoutes = preload("res://testing/suites/rrf_exit_route_treehouse.gd")
const StoreRoutes = preload("res://testing/suites/rrf_exit_route_store.gd")
const WeekDaysRoutes = preload("res://testing/suites/rrf_exit_route_week_days.gd")
const WordProblemsRoutes = preload("res://testing/suites/rrf_exit_route_word_problems.gd")
const PictureSpellingRoutes = preload("res://testing/suites/rrf_exit_route_picture_spelling.gd")
const MissingWordsRoutes = preload("res://testing/suites/rrf_exit_route_missing_words.gd")
const WordBlendsRoutes = preload("res://testing/suites/rrf_exit_route_word_blends.gd")
const CoinCounterRoutes = preload("res://testing/suites/rrf_exit_route_coin_counter.gd")
const WorkshopRoutes = preload("res://testing/suites/rrf_exit_route_workshop.gd")
const StudioRoutes = preload("res://testing/suites/rrf_exit_route_studio.gd")
const AnimalMapRoutes = preload("res://testing/suites/rrf_exit_route_animal_map.gd")
const FeelingsRoutes = preload("res://testing/suites/rrf_exit_route_feelings.gd")
const AnimalRiddlesRoutes = preload("res://testing/suites/rrf_exit_route_animal_riddles.gd")
const BoardMeasureRoutes = preload("res://testing/suites/rrf_exit_route_board_measure.gd")
const MissingNotesRoutes = preload("res://testing/suites/rrf_exit_route_missing_notes.gd")
const PicturePaintingRoutes = preload("res://testing/suites/rrf_exit_route_picture_painting.gd")
const FinaleRoutes = preload("res://testing/suites/rrf_exit_route_finale.gd")

var module: RrfModule

static func all_routes() -> Array:
	return OpeningRoutes.ROUTES + SignInRoutes.ROUTES + HubRoutes.ROUTES + TravelRoutes.ROUTES + ProgressClockRoutes.ROUTES + OptionsRoutes.ROUTES + LeavingRoutes.ROUTES + TreehouseRoutes.ROUTES + PictureSpellingRoutes.ROUTES + MissingWordsRoutes.ROUTES + WordBlendsRoutes.ROUTES + StoreRoutes.ROUTES + WeekDaysRoutes.ROUTES + WordProblemsRoutes.ROUTES + CoinCounterRoutes.ROUTES + WorkshopRoutes.ROUTES + AnimalMapRoutes.ROUTES + AnimalRiddlesRoutes.ROUTES + BoardMeasureRoutes.ROUTES + StudioRoutes.ROUTES + FeelingsRoutes.ROUTES + MissingNotesRoutes.ROUTES + PicturePaintingRoutes.ROUTES + FinaleRoutes.ROUTES

func leave(portal_host: Node, route: String) -> bool:
	module = portal_host.module
	_begin(portal_host)
	if route in OpeningRoutes.ROUTES:
		_go(module.replace_screen.bind("opening"))
		if not OpeningRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in SignInRoutes.ROUTES:
		if not SignInRoutes.prepare(module):
			return false
		_go(module.replace_screen.bind("sign_in"))
		if not SignInRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in HubRoutes.ROUTES:
		if not HubRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("hub"))
		if not HubRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in TravelRoutes.ROUTES:
		if not TravelRoutes.prepare(module):
			return false
		_go(module.replace_screen.bind("hub"))
		if not TravelRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in ProgressClockRoutes.ROUTES:
		if not ProgressClockRoutes.prepare(module):
			return false
		_go(module.replace_screen.bind("progress_clock"))
		if not ProgressClockRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in OptionsRoutes.ROUTES:
		if not OptionsRoutes.prepare(module):
			return false
		_go(module.replace_screen.bind("hub"))
		if not OptionsRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in LeavingRoutes.ROUTES:
		if not LeavingRoutes.prepare(module):
			return false
		_go(module.replace_screen.bind(LeavingRoutes.first_screen(route)))
		if not LeavingRoutes.reach(module, clock, route):
			return false
		if route in LeavingRoutes.LAUNCHER_ROUTES:
			module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in TreehouseRoutes.ROUTES:
		if not TreehouseRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("treehouse"))
		if not TreehouseRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in StoreRoutes.ROUTES:
		if not StoreRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("store"))
		if not StoreRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in WeekDaysRoutes.ROUTES:
		if not WeekDaysRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("week_days"))
		if not WeekDaysRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in WordProblemsRoutes.ROUTES:
		if not WordProblemsRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("word_problems"))
		if not WordProblemsRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in CoinCounterRoutes.ROUTES:
		if not CoinCounterRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("coin_counter"))
		if not CoinCounterRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in PictureSpellingRoutes.ROUTES:
		if not PictureSpellingRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("picture_spelling"))
		if not PictureSpellingRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in MissingWordsRoutes.ROUTES:
		if not MissingWordsRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("missing_words"))
		if not MissingWordsRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in WordBlendsRoutes.ROUTES:
		if not WordBlendsRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("word_blends"))
		if not WordBlendsRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in WorkshopRoutes.ROUTES:
		if not WorkshopRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("workshop"))
		if not WorkshopRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in AnimalMapRoutes.ROUTES:
		if not AnimalMapRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("animal_map"))
		if not AnimalMapRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in AnimalRiddlesRoutes.ROUTES:
		if not AnimalRiddlesRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("animal_riddles"))
		if not AnimalRiddlesRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in BoardMeasureRoutes.ROUTES:
		if not BoardMeasureRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("board_measure"))
		if not BoardMeasureRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in StudioRoutes.ROUTES:
		if not StudioRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("studio"))
		if not StudioRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in FeelingsRoutes.ROUTES:
		if not FeelingsRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("feelings"))
		if not FeelingsRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in MissingNotesRoutes.ROUTES:
		if not MissingNotesRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("missing_notes"))
		if not MissingNotesRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in PicturePaintingRoutes.ROUTES:
		if not PicturePaintingRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("picture_painting"))
		if not PicturePaintingRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	if route in FinaleRoutes.ROUTES:
		if not FinaleRoutes.prepare(module, route):
			return false
		_go(module.replace_screen.bind("finale"))
		if not FinaleRoutes.reach(module, clock, route):
			return false
		module.leave_game()
		_step_until(func(): return exited)
		return exited
	return false

func _module() -> TlcShellModule:
	return module
