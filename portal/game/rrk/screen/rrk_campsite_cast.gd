class_name RrkCampsiteCast
extends RefCounted

signal clip_finished(side: int, index: int, sequence_name: String)

enum Side { MATTIE, CHARLIE }

const IDLE_INDEX = 0
const NO_NEW_INDEX = 1
const EXTRA_INDEX = 2
const SPECIAL_INDEX = 3
const TALK_INDEX = 1
const CHARLIE_TALK_INDEX = 7
const EXIT_INDEX = 8
const ENTER_INDEX = 9
const MOVIE_INDEX = 10
const IDLE_SEQUENCE = "Idle"
const TALK_SEQUENCE = "Talk"
const START_TALK_SEQUENCE = "StartTalk"
const REST_SEQUENCE = "Rest"
const MOVIE_SEQUENCE = "Movie13"
const WALK_OFF_PREFIX = "ToP"
const SPECIAL_SEQUENCE = "Special"
const EXTRA_SEQUENCE = "Extra"
const NO_NEW_SEQUENCE = "NoNew"
const SUPPLY_SEQUENCE_FORMAT = "P%dStuff"
const SUPPLY_SPRITE_OFFSET = 3
const SHARED_SUPPLY_PATH = 3
const LAST_SUPPLY_CODE = 5
const LAST_BONUS_CODE = 10
const SITE_FULL_CODE = 11

var mattie: Array = []
var charlie: Array = []
var lenny: RrkAnimationPlayer = null
var talk_handles: Dictionary = {Side.MATTIE: TlcSoundPool.NO_HANDLE, Side.CHARLIE: TlcSoundPool.NO_HANDLE}
var lenny_handle = TlcSoundPool.NO_HANDLE
var pool: TlcSoundPool = null
var _clips: Dictionary = {Side.MATTIE: {}, Side.CHARLIE: {}}
var _homes: Dictionary = {}

func build(add_player: Callable, sound_pool: TlcSoundPool) -> void:
	pool = sound_pool
	for index in RrkAssets.CAMPSITE_MATTIE_SHEET_NUMBERS.size():
		mattie.append(_add(add_player, Side.MATTIE, index, RrkAssets.campsite_mattie_sheet(index), RrkAssets.CAMPSITE_MATTIE_LAYER))
	for index in RrkAssets.CAMPSITE_CHARLIE_SHEET_NUMBERS.size():
		charlie.append(_add(add_player, Side.CHARLIE, index, RrkAssets.campsite_charlie_sheet(index), RrkAssets.CAMPSITE_CHARLIE_LAYER))
	lenny = add_player.call(RrkAssets.CAMPSITE_SPEAKER, RrkAssets.CAMPSITE_FIXTURE_LAYER)
	if lenny != null:
		lenny.sequence_finished.connect(_on_lenny_finished)
	show_idle()

func players(side: int) -> Array:
	return mattie if side == Side.MATTIE else charlie

func idle_player(side: int) -> RrkAnimationPlayer:
	return players(side)[IDLE_INDEX]

func idle_rect(side: int) -> Rect2i:
	var player = idle_player(side)
	return Rect2i(player.placed_position(), player.cel_regions[0].size)

func is_busy(side: int) -> bool:
	return not _clips[side].is_empty()

func current_clip(side: int) -> Dictionary:
	return _clips[side]

func is_talking(side: int) -> bool:
	return talk_handles[side] != TlcSoundPool.NO_HANDLE

func lenny_talking() -> bool:
	return lenny_handle != TlcSoundPool.NO_HANDLE

func show_idle() -> void:
	for side in [Side.MATTIE, Side.CHARLIE]:
		_settle(side)

func hide_side(side: int) -> void:
	_show_only(side, -1)

func play(side: int, index: int, sequence_name: String) -> bool:
	var list = players(side)
	if index < 0 or index >= list.size() or list[index] == null or not list[index].has_sequence(sequence_name):
		return false
	_show_only(side, index)
	_clips[side] = {"index": index, "sequence": sequence_name}
	if not list[index].play_sequence(sequence_name):
		_settle(side)
		return false
	return true

func talk(side: int, index: int, clip_key: String) -> int:
	stop_side(side)
	var handle = pool.play(clip_key, TlcSoundChannel.Category.SPEECH)
	talk_handles[side] = handle
	play(side, index, TALK_SEQUENCE)
	return handle

func stop_side(side: int) -> void:
	if talk_handles[side] != TlcSoundPool.NO_HANDLE:
		pool.stop(talk_handles[side])
		talk_handles[side] = TlcSoundPool.NO_HANDLE
	_settle(side)

func stop_clips() -> void:
	stop_side(Side.MATTIE)
	stop_side(Side.CHARLIE)

func walk_off(path: int, layer: int) -> bool:
	if not play(Side.MATTIE, EXIT_INDEX, WALK_OFF_PREFIX + str(path)):
		return false
	mattie[EXIT_INDEX].z_index = layer
	return true

func lenny_talk(clip_key: String) -> int:
	stop_lenny()
	lenny_handle = pool.play(clip_key, TlcSoundChannel.Category.SPEECH)
	if lenny != null:
		lenny.play_sequence(START_TALK_SEQUENCE)
	return lenny_handle

func stop_lenny() -> void:
	if lenny_handle != TlcSoundPool.NO_HANDLE:
		pool.stop(lenny_handle)
		lenny_handle = TlcSoundPool.NO_HANDLE
	_rest_lenny()

func announce(code: int) -> bool:
	var sprite = NO_NEW_INDEX
	var sequence_name = NO_NEW_SEQUENCE
	if code >= 1 and code <= LAST_SUPPLY_CODE:
		var supply_path = SHARED_SUPPLY_PATH if code == LAST_SUPPLY_CODE else code
		sprite = supply_path + SUPPLY_SPRITE_OFFSET
		sequence_name = SUPPLY_SEQUENCE_FORMAT % supply_path
	elif code > LAST_SUPPLY_CODE and code <= LAST_BONUS_CODE:
		sprite = SPECIAL_INDEX
		sequence_name = SPECIAL_SEQUENCE
	elif code == SITE_FULL_CODE:
		sprite = EXTRA_INDEX
		sequence_name = EXTRA_SEQUENCE
	var mattie_started = play(Side.MATTIE, sprite, sequence_name)
	var charlie_started = play(Side.CHARLIE, sprite, sequence_name)
	return mattie_started or charlie_started

func on_sound_finished(handle: int) -> void:
	for side in [Side.MATTIE, Side.CHARLIE]:
		if talk_handles[side] == handle:
			talk_handles[side] = TlcSoundPool.NO_HANDLE
			_settle(side)
	if lenny_handle == handle:
		lenny_handle = TlcSoundPool.NO_HANDLE
		_rest_lenny()

func all_players() -> Array:
	var result: Array = []
	for player in mattie + charlie + [lenny]:
		if player != null:
			result.append(player)
	return result

func _add(add_player: Callable, side: int, index: int, sheet_key: String, layer: int) -> RrkAnimationPlayer:
	if sheet_key.is_empty():
		return null
	var player = add_player.call(sheet_key, layer)
	if player == null:
		return null
	_homes[player] = RrkSheetLoader.home_position(player)
	player.sequence_finished.connect(_on_player_finished.bind(side, index))
	return player

func _show_only(side: int, index: int) -> void:
	var list = players(side)
	for ii in list.size():
		if list[ii] != null:
			list[ii].visible = ii == index

func _settle(side: int) -> void:
	_clips[side] = {}
	var idle = idle_player(side)
	for player in players(side):
		if player != null and player != idle:
			player.stop()
	_show_only(side, IDLE_INDEX)
	if idle != null:
		idle.set_placed_position(_homes[idle])
		idle.show_cel(0)

func _rest_lenny() -> void:
	if lenny != null:
		lenny.play_sequence(REST_SEQUENCE)

func _on_player_finished(sequence_name: String, side: int, index: int) -> void:
	var clip: Dictionary = _clips[side]
	if clip.is_empty() or clip.index != index or clip.sequence != sequence_name:
		return
	if sequence_name == TALK_SEQUENCE and talk_handles[side] != TlcSoundPool.NO_HANDLE:
		players(side)[index].play_sequence(TALK_SEQUENCE)
		return
	if not sequence_name.begins_with(WALK_OFF_PREFIX):
		_settle(side)
	clip_finished.emit(side, index, sequence_name)

func _on_lenny_finished(sequence_name: String) -> void:
	if not lenny_talking():
		return
	if sequence_name == START_TALK_SEQUENCE or sequence_name == TALK_SEQUENCE:
		lenny.play_sequence(TALK_SEQUENCE)
