class_name RrkDanceHallScreen
extends RrkCampScreen

const BUTTON_PREFIX = "song_"
const INSTRUMENT_PREFIX = "instrument_"
const BACK_SPOT = "back"
const CAMPSITE_SCREEN = "campsite"

var dancer: RrkAnimationPlayer = null
var table: RrkAnimationPlayer = null
var back_button: RrkAnimationPlayer = null
var buttons: Array = []
var instruments: Array = []
var bubbles: Array = []
var song_handle = TlcSoundPool.NO_HANDLE
var intro_handle = TlcSoundPool.NO_HANDLE
var current_button = RrkDanceHallRules.NO_BUTTON
var played_songs: Array = []

static func button_spot(button: int) -> String:
	return BUTTON_PREFIX + str(button)

static func instrument_spot(index: int) -> String:
	return INSTRUMENT_PREFIX + str(index)

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	show_scene(RrkAssets.DANCE_HALL_PALETTE, RrkAssets.DANCE_HALL_BACKGROUND)
	_build_art()
	_register_spots()
	rest_dancer()
	intro_handle = play_clip(RrkAssets.DANCE_HALL_INTRO_SOUND)

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if pool != null:
		_stop_song()
		pool.stop(intro_handle)
	free_players()
	buttons.clear()
	instruments.clear()
	bubbles.clear()
	dancer = null
	table = null
	back_button = null

func on_hotspot(spot_name: String) -> void:
	if spot_name == BACK_SPOT:
		handle_back()
	elif spot_name.begins_with(BUTTON_PREFIX):
		choose_song(int(spot_name.trim_prefix(BUTTON_PREFIX)))
	elif spot_name.begins_with(INSTRUMENT_PREFIX):
		play_instrument(int(spot_name.trim_prefix(INSTRUMENT_PREFIX)))

func handle_back() -> void:
	module.replace_screen(CAMPSITE_SCREEN, RrkAssets.CampsiteMode.DANCE_HALL)

func choose_song(button: int) -> bool:
	var song = RrkDanceHallRules.song_for(button)
	if song.is_empty():
		return false
	_stop_song()
	current_button = button
	played_songs.append(song.clip)
	song_handle = pool.play(song.clip)
	dancer.set_placed_position(RrkAssets.DANCE_HALL_DANCER_POSITION)
	dancer.play_sequence(song.dance)
	table.play_sequence(RrkAssets.DANCE_HALL_TABLE_SEQUENCE)
	return true

func play_instrument(index: int) -> bool:
	if index < 0 or index >= instruments.size():
		return false
	var instrument: RrkAnimationPlayer = instruments[index]
	instrument.set_placed_position(RrkAssets.DANCE_HALL_INSTRUMENT_POSITIONS[index])
	return instrument.play_sequence(RrkAssets.DANCE_HALL_INSTRUMENT_SEQUENCE)

func rest_dancer() -> void:
	dancer.set_placed_position(RrkAssets.DANCE_HALL_DANCER_POSITION)
	dancer.show_cel(RrkAssets.DANCE_HALL_DANCER_REST_CEL)
	table.show_cel(0)
	current_button = RrkDanceHallRules.NO_BUTTON

func is_song_playing() -> bool:
	return song_handle != TlcSoundPool.NO_HANDLE

func _stop_song() -> void:
	var handle = song_handle
	song_handle = TlcSoundPool.NO_HANDLE
	if handle != TlcSoundPool.NO_HANDLE:
		pool.stop(handle)

func _build_art() -> void:
	dancer = load_sheet(RrkAssets.DANCE_HALL_DANCER, RrkAssets.DANCE_HALL_DANCER_LAYER)
	table = load_sheet(RrkAssets.DANCE_HALL_TABLE, RrkAssets.DANCE_HALL_TABLE_LAYER)
	for ii in RrkAssets.DANCE_HALL_INSTRUMENTS.size():
		instruments.append(load_sheet(RrkAssets.DANCE_HALL_INSTRUMENTS[ii], RrkAssets.DANCE_HALL_INSTRUMENT_LAYERS[ii]))
	for ii in RrkAssets.DANCE_HALL_BUBBLES.size():
		var bubble = load_sheet(RrkAssets.DANCE_HALL_BUBBLES[ii], RrkAssets.DANCE_HALL_BUBBLE_LAYER)
		bubble.play_sequence(RrkAssets.DANCE_HALL_BUBBLE_SEQUENCES[ii])
		bubbles.append(bubble)
	for button in RrkDanceHallRules.button_count():
		var player = load_sheet(RrkAssets.DANCE_HALL_BUTTONS, RrkAssets.DANCE_HALL_BUTTON_LAYER)
		player.set_placed_position(RrkAssets.DANCE_HALL_BUTTON_ORIGIN)
		player.show_cel(RrkDanceHallRules.button_cel(button))
		buttons.append(player)
	back_button = load_sheet(RrkAssets.DANCE_HALL_BACK, RrkAssets.DANCE_HALL_BACK_LAYER)
	back_button.set_placed_position(RrkAssets.DANCE_HALL_BACK_POSITION)
	back_button.show_cel(0)

func _register_spots() -> void:
	for index in instruments.size():
		var instrument: RrkAnimationPlayer = instruments[index]
		hotspots.add_rect(instrument_spot(index), Rect2i(RrkAssets.DANCE_HALL_INSTRUMENT_POSITIONS[index], instrument.cel_regions[0].size))
	for button in buttons.size():
		var player: RrkAnimationPlayer = buttons[button]
		hotspots.add_predicate(button_spot(button), RrkAssets.DANCE_HALL_BUTTON_RECTS[button], player.current_cel_pixel)
		add_button_face(button_spot(button), player, RrkDanceHallRules.button_cel(button), true)
	hotspots.add_rect(BACK_SPOT, Rect2i(back_button.placed_position(), back_button.cel_regions[0].size))
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_EAST
	add_button_face(BACK_SPOT, back_button, 0, true)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)

func _on_sound_finished(handle: int, _key: String) -> void:
	if handle == intro_handle:
		intro_handle = TlcSoundPool.NO_HANDLE
	elif handle == song_handle:
		song_handle = TlcSoundPool.NO_HANDLE
		rest_dancer()
