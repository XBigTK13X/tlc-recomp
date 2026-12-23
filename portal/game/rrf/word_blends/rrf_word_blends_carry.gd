class_name RrfWordBlendsCarry
extends RefCounted

const FIELD_CARRIES = "carries"
const FIELD_CARRY_SOUND = "carry_sound"
const FIELD_RIGHT_ACTION = "right_action"
const FIELD_WRONG_ACTION = "wrong_action"
const FIELD_HELPER = "helper"
const FIELD_FIGURE = "figure"
const FIELD_SOUND = "sound"
const EFFECT_PRIORITY = 5

var step_index = -1
var _screen: RrfScreen = null
var _table: Dictionary = {}
var _board: RrfWordBlendsBoard = null
var _helper: RrfCharacter = null
var _sounds: TlcSoundPool = null
var _helper_track: RrfTrack = null
var _figure_track: RrfTrack = null
var _figure: RrfCharacter = null
var _carry_handle = TlcSoundPool.NO_HANDLE
var _is_running = false
var _is_carry = false
var _place = 0

static func create(screen: RrfScreen, table: Dictionary, board: RrfWordBlendsBoard, helper: RrfCharacter, sounds: TlcSoundPool) -> RrfWordBlendsCarry:
	var carry = RrfWordBlendsCarry.new()
	carry._screen = screen
	carry._table = table
	carry._board = board
	carry._helper = helper
	carry._sounds = sounds
	return carry

func carry_action(place: int) -> RrfQueueAction:
	return RrfQueueAction.create(_begin_carry.bind(place), _advance, _is_busy, _finish)

func verdict_action(place: int, verdict: RrfWordBlendsRules.Verdict) -> RrfQueueAction:
	var field = FIELD_RIGHT_ACTION if verdict == RrfWordBlendsRules.Verdict.RIGHT else FIELD_WRONG_ACTION
	return RrfQueueAction.create(_begin_verdict.bind(place, field), _advance, _is_busy, _finish)

func _begin_carry(place: int) -> void:
	_begin(place, _table[FIELD_CARRIES][place], true)
	_carry_handle = _play(str(_table[FIELD_CARRY_SOUND]))

func _begin_verdict(place: int, field: String) -> void:
	var action: Dictionary = _table[field]
	_begin(place, action, false)
	_play(str(action[FIELD_SOUND]))

func _begin(place: int, tracks: Dictionary, is_carry: bool) -> void:
	_place = place
	_is_carry = is_carry
	_is_running = true
	step_index = -1
	_figure = _board.figure_at(place)
	_helper_track = _screen.module.clips().clip(str(tracks[FIELD_HELPER])).track
	_figure_track = _screen.module.clips().clip(str(tracks[FIELD_FIGURE])).track

func _advance() -> void:
	step_index += 1
	if step_index >= _helper_track.frame_count:
		return
	_helper.show_track_frame(_helper_track, step_index)
	if _is_carry and step_index == 0:
		_board.take(_place)
	if _is_carry and step_index == _helper_track.frame_count - 1:
		_figure.show_pose(RrfAssets.WORD_BLENDS_HELD_POSE)
	else:
		_figure.show_track_frame(_figure_track, step_index)

func _is_busy() -> bool:
	return _is_running and (step_index < _helper_track.frame_count or _sounds.is_active(_carry_handle))

func _finish() -> void:
	if _is_running and not _is_carry:
		_figure.hide()
	_is_running = false

func _play(key: String) -> int:
	return _sounds.play(key, TlcSoundChannel.Category.EFFECT, 0.0, false, EFFECT_PRIORITY)
