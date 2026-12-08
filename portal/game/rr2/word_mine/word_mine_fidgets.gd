class_name Rr2WordMineFidgets
extends RefCounted

enum Mood { NONE, WAITING, WORKING }

const WAITING_TICKS = Vector2i(30, 119)
const WORKING_TICKS = Vector2i(10, 29)
const WAITING_TRACKS = [3, 3, 3, 3, 3, 2]
const WORKING_TRACKS = [1, 1, 2, 3, 3, 3]

var screen: Rr2WordMineScreen
var _mood = Mood.NONE
var _countdown: int = 0

static func create(fidget_screen: Rr2WordMineScreen) -> Rr2WordMineFidgets:
	var fidgets = Rr2WordMineFidgets.new()
	fidgets.screen = fidget_screen
	return fidgets

func tick() -> void:
	_restore_empty_head()
	var mood = _current_mood()
	if mood != _mood:
		_mood = mood
		_restart_countdown()
		return
	if mood == Mood.NONE:
		return
	_countdown -= 1
	if _countdown > 0:
		return
	_restart_countdown()
	var channel: TlcSoundChannel = screen.sound_channel()
	if channel.is_playing() or screen.head_list.running or screen.board.is_posing():
		return
	var tracks = WAITING_TRACKS if mood == Mood.WAITING else WORKING_TRACKS
	screen.board.show_idle_head(tracks[screen.stage.random.randi_range(0, tracks.size() - 1)])

func _current_mood() -> Mood:
	if screen.phase == Rr2WordMineScreen.Phase.IDLE:
		return Mood.WAITING
	if screen.phase == Rr2WordMineScreen.Phase.RESOLVING or screen.lessons.sending:
		return Mood.WORKING
	return Mood.NONE

func _restart_countdown() -> void:
	var ticks = WAITING_TICKS if _mood == Mood.WAITING else WORKING_TICKS
	_countdown = screen.stage.random.randi_range(ticks.x, ticks.y)

func _restore_empty_head() -> void:
	var board = screen.board
	if not board.head.is_active() and not board.idle_head.is_active() and not board.is_posing():
		board.set_head(Rr2Assets.SheetTrack.FIRST)
