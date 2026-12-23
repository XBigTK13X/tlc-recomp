class_name RrfWeekDaysGame
extends RrfOutsideGame

const FIELD_TURTLE_SOUND = "turtle_sound"
const FIELD_SPLASH_SOUND = "splash_sound"
const FIELD_WILDLIFE_SOUNDS = "wildlife_sounds"
const FIELD_WRONG = "wrong"
const FIELD_SOLVED_LINES = "solved_lines"
const FIELD_HOP = "hop"
const FIELD_CLIP = "clip"
const WATER_TIMER = "week_days_water"
const WRONG_SITE = "week_days_wrong"

var rules: RrfWeekDaysRules = null
var board: RrfWeekDaysBoard = null
var water: RrfWeekDaysWater = null
var wildlife: RrfWeekDaysWildlife = null
var hop: RrfWeekDaysHop = null

func build() -> void:
	var pick: RrfRandomPick = screen.module.random_pick
	var table: Dictionary = screen.talk.table()
	rules = RrfWeekDaysRules.create(table, pick, pick.random)
	rules.deal(screen.session().solved(screen.place_config.place) if screen.session().has_active() else 0)
	board = RrfWeekDaysBoard.create(screen, rules, table)
	water = RrfWeekDaysWater.create(screen, rules, board)
	wildlife = RrfWeekDaysWildlife.create(screen, table[FIELD_WILDLIFE_SOUNDS])
	screen.start_repeating(WATER_TIMER, RrfAssets.WEEK_DAYS_WATER_MILLISECONDS, water.step)

func on_press(_spot: String, point: Vector2i) -> void:
	var day = board.turtle_at(point)
	var verdict = rules.press(day)
	if verdict == RrfWeekDaysRules.Verdict.NONE:
		return
	var table: Dictionary = screen.talk.table()
	_play(str(table[FIELD_TURTLE_SOUND]))
	if verdict == RrfWeekDaysRules.Verdict.WRONG:
		_play(str(table[FIELD_SPLASH_SOUND]))
		board.dive(day)
		water.refresh()
		var variants: Array = table[FIELD_WRONG][day]
		screen.say(variants[screen.pick(WRONG_SITE, variants.size())])
		return
	screen.lock_input()
	for sunk in rules.surface():
		board.rise(sunk)
	board.swim(day)
	water.refresh()

func cursor_for(_spot: String, point: Vector2i) -> int:
	if board.turtle_at(point) == RrfWeekDaysRules.NO_DAY:
		return RrfAssets.CursorNumber.ARROW
	return RrfAssets.CursorNumber.POINTING

func on_tick() -> void:
	wildlife.tick()
	var arrived = board.tick()
	if arrived != RrfWeekDaysRules.NO_DAY:
		_arrive(arrived)

func idle_lines() -> Array:
	return screen.talk.hint_lines(RrfWeekDaysPlace.TURTLE)

func release() -> void:
	screen.stop_repeating(WATER_TIMER)
	if hop != null:
		hop.clear()

func _arrive(day: int) -> void:
	screen.unlock_input()
	rules.place(day)
	water.refresh()
	if not rules.is_complete():
		screen.refresh_cursor()
		return
	screen.session().count_solved(screen.place_config.place)
	screen.start_solving(_fill_solving)

func _play(key: String) -> void:
	screen.sounds.play(key, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)

func _fill_solving(queue: RrfClipQueue) -> void:
	var table: Dictionary = screen.talk.table()
	var turtle: RrfCharacter = screen.talk.characters[RrfWeekDaysPlace.TURTLE]
	for line in table[FIELD_SOLVED_LINES]:
		queue.add_clip(screen.module.clips().clip(str(line[FIELD_CLIP])), turtle)
	hop = RrfWeekDaysHop.create(screen, table[FIELD_HOP], screen.talk.characters[screen.place_config.rabbit_name], turtle)
	queue.add_action(hop.action())
