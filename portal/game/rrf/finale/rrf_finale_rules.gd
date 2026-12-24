class_name RrfFinaleRules
extends RefCounted

enum State { OPENING, WAITING, TALKING, FIGURES_LEAVE, CURTAIN_OPENS, FILM, CURTAIN_CLOSES, FIGURES_COME, CORD_PULLED, QUESTION, FAREWELL }
enum Reminder { AUDIENCE, FIRST, SECOND, CHEER }
enum Action { NOTHING, CUT, FILM, TALK, SONG, LEAVE, CLOSE_CURTAIN, ASK }
enum Region { SINGER, CORD, RABBIT, MIDDLE, TOP, LOW, BACKGROUND }

const FIGURE_REGIONS = [Region.TOP, Region.MIDDLE, Region.LOW]
const CURTAIN_MARGIN_FRAMES = 30
const STOP_MARGIN_FRAMES = 40
const REMINDER_TICKS = 250
const BLINK_PAUSE_TICKS = 10
const BLINK_PAUSE_CHOICES = 60

var _movie_counts: Dictionary = {}
var _reminder = Reminder.AUDIENCE
var _blink_ticks: Array[int] = []
var _blinking: Array[bool] = []

func _init() -> void:
	for figure in RrfAssets.FINALE_FIGURES:
		_blink_ticks.append(int(figure.first_blink))
		_blinking.append(false)

static func figure_of(region: int) -> int:
	return FIGURE_REGIONS.find(region)

static func region_at(point: Vector2i) -> int:
	for region in RrfAssets.FINALE_REGIONS.size():
		if RrfAssets.FINALE_REGIONS[region].has_point(point):
			return region
	return Region.BACKGROUND

static func curtain_must_close(frame: int, frame_count: int) -> bool:
	return frame > frame_count - CURTAIN_MARGIN_FRAMES

static func film_may_stop(frame: int, frame_count: int, is_over: bool) -> bool:
	return is_over or frame <= frame_count - STOP_MARGIN_FRAMES

func next_movie(figure_name: String) -> String:
	for figure in RrfAssets.FINALE_FIGURES:
		if figure.name == figure_name:
			var count = int(_movie_counts.get(figure_name, 0))
			_movie_counts[figure_name] = count + 1
			return figure.movies[count % figure.movies.size()]
	return ""

func next_reminder() -> Reminder:
	var step = _reminder
	_reminder = (_reminder + 1) % Reminder.size() as Reminder
	return step

func restart_reminders() -> void:
	_reminder = Reminder.AUDIENCE

func press(state: State, region: int, is_first_visit: bool) -> Action:
	match state:
		State.OPENING:
			return Action.NOTHING if is_first_visit else Action.CUT
		State.WAITING, State.TALKING:
			if figure_of(region) >= 0:
				return Action.FILM
			match region:
				Region.RABBIT:
					return Action.TALK
				Region.SINGER:
					return Action.SONG
				Region.CORD:
					return Action.LEAVE
			return Action.CUT
		State.FILM:
			return Action.CLOSE_CURTAIN
		State.CORD_PULLED:
			return Action.ASK
	return Action.NOTHING

func step_blinks(random: RandomNumberGenerator) -> Array:
	var shown: Array = []
	for ii in _blink_ticks.size():
		if _blinking[ii]:
			_blinking[ii] = false
			_blink_ticks[ii] = BLINK_PAUSE_TICKS + random.randi_range(0, BLINK_PAUSE_CHOICES - 1)
		else:
			_blink_ticks[ii] -= 1
			if _blink_ticks[ii] <= 0:
				_blinking[ii] = true
				shown.append(ii)
	return shown
