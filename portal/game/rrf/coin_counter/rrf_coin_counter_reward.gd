class_name RrfCoinCounterReward
extends RefCounted

enum Phase { NONE, SHOW, PRESENT, PICTURE, COUNTING }

const FIELD_PRESENT = "present"
const FIELD_SHEET = "sheet"
const FIELD_RABBIT = "rabbit"
const FIRST_TRACK = 0
const SHOW_TICKS = 80
const DOOR_CLOSED = 0
const DOOR_HALF = 1
const DOOR_OPEN = 2
const FIRST_FLIGHT_STEP = 2
const PRESENT_FRAMES = 21
const PRESENT_END_STEP = FIRST_FLIGHT_STEP + PRESENT_FRAMES
const LAST_STEP = PRESENT_END_STEP + 2

var phase = Phase.NONE
var step = 0
var present_actor: TlcActor = null
var shimmer: TlcActor = null
var cut: RrfCoinCounterCut = null
var _screen: RrfScreen = null
var _activity = ""
var _rules: RrfCoinCounterRules = null
var _board: RrfCoinCounterBoard = null
var _talk: RrfCoinCounterTalk = null
var _speeches: RrfCoinCounterSpeeches = null
var _sounds: TlcSoundPool = null
var _table: Dictionary = {}
var _row: Dictionary = {}
var _play_effect = Callable()
var _count = Callable()
var _present_handle = TlcSoundPool.NO_HANDLE
var _skips_picture = false

static func create(screen: RrfScreen, activity: String, rules: RrfCoinCounterRules, board: RrfCoinCounterBoard, talk: RrfCoinCounterTalk, speeches: RrfCoinCounterSpeeches, table: Dictionary, sounds: TlcSoundPool) -> RrfCoinCounterReward:
	var reward = RrfCoinCounterReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._rules = rules
	reward._board = board
	reward._talk = talk
	reward._speeches = speeches
	reward._table = table
	reward._sounds = sounds
	reward.cut = RrfCoinCounterCut.create(screen, talk)
	return reward

func start(play_effect: Callable, count: Callable) -> void:
	_play_effect = play_effect
	_count = count
	_skips_picture = false
	phase = Phase.SHOW
	step = 0
	shimmer = _screen.create_actor(RrfAssets.COIN_COUNTER_SHIMMER_SHEET, RrfAssets.COIN_COUNTER_LIT_LAYER)
	shimmer.play(FIRST_TRACK)
	shimmer.step()
	_play_effect.call(RrfAssets.COIN_COUNTER_SHOW_SOUND)
	_talk.say(_speeches.show())
	_talk.start()

func is_round_pending() -> bool:
	return phase == Phase.PRESENT or phase == Phase.PICTURE

func tick() -> void:
	match phase:
		Phase.SHOW:
			step += 1
			if step >= SHOW_TICKS:
				_start_present()
		Phase.PRESENT:
			step += 1
			_step_present()
		Phase.PICTURE:
			if not _talk.is_speaking():
				_finish_picture()

func skip() -> void:
	if phase == Phase.PICTURE:
		_finish_picture()
	elif phase == Phase.PRESENT:
		_skips_picture = true
		if step < PRESENT_END_STEP:
			step = PRESENT_END_STEP
			_step_present()

func clear() -> void:
	cut.close()
	_sounds.stop(_present_handle)
	phase = Phase.NONE

func _start_present() -> void:
	_talk.clear()
	phase = Phase.PRESENT
	step = 0
	_row = _rules.present(_screen.session().rounds(_activity))
	_present_handle = _play_effect.call(RrfAssets.COIN_COUNTER_PRESENT_SOUND)
	_board.door.show_frame(FIRST_TRACK, DOOR_HALF)

func _step_present() -> void:
	if step == 1:
		_board.door.show_frame(FIRST_TRACK, DOOR_OPEN)
	elif step >= FIRST_FLIGHT_STEP and step < PRESENT_END_STEP:
		if step == FIRST_FLIGHT_STEP:
			_undress()
			present_actor = _screen.create_actor(str(int(_row[FIELD_SHEET])), RrfAssets.COIN_COUNTER_PRESENT_LAYER)
		present_actor.show_frame(FIRST_TRACK, step - FIRST_FLIGHT_STEP)
	elif step == PRESENT_END_STEP:
		_undress()
		_screen.release_actor(present_actor)
		present_actor = null
		_sounds.stop(_present_handle)
		_board.door.show_frame(FIRST_TRACK, DOOR_HALF)
	elif step == PRESENT_END_STEP + 1:
		_board.door.show_frame(FIRST_TRACK, DOOR_CLOSED)
	elif step >= LAST_STEP:
		if _skips_picture:
			_finish_count()
		else:
			phase = Phase.PICTURE
			cut.open(str(int(_row[FIELD_RABBIT])), int(_table[FIELD_PRESENT]))

func _undress() -> void:
	if shimmer != null:
		_screen.release_actor(shimmer)
		shimmer = null
	for actor in _board.worn:
		actor.hide_actor()

func _finish_picture() -> void:
	cut.close()
	_finish_count()

func _finish_count() -> void:
	phase = Phase.COUNTING
	_count.call()
