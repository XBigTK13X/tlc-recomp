class_name RrkCampLibraryShelf
extends RefCounted

const SPOT_STORY_BOOK = "story_book_"
const SPOT_MATTIE = "mattie"
const CINDERELLA = "cinderella"
const HUCK_FINN = "huck_finn"
const CENTIPEDE = "centipede"
const GOOSE = "goose"
const HUMPTY = "humpty"
const CHARACTERS = [GOOSE, HUCK_FINN, CINDERELLA, HUMPTY]
const REMINDER_COUNT = 8
const NO_HINT = -1

var screen: RrkCampLibraryScreen = null
var characters: Dictionary = {}
var centipede: RrkAnimationPlayer = null
var centipede_still: RrkAnimationPlayer = null
var idle_elapsed = 0
var hint_elapsed = 0
var hint_step = NO_HINT
var hover_elapsed = 0
var _hovered = ""

func _init(owner_screen: RrkCampLibraryScreen) -> void:
	screen = owner_screen
	centipede_still = screen.load_sheet(RrkAssets.LIBRARY_CENTIPEDE_STILL, RrkAssets.LIBRARY_LAYER_CENTIPEDE_STILL)
	centipede = screen.load_sheet(RrkAssets.LIBRARY_CENTIPEDE, RrkAssets.LIBRARY_LAYER_CENTIPEDE)
	centipede.visible = false
	centipede.sequence_finished.connect(func(_name): centipede.visible = false)
	for character in CHARACTERS:
		characters[character] = screen.load_sheet(RrkAssets.LIBRARY_CHARACTER_SHEETS[character], RrkAssets.LIBRARY_CHARACTER_LAYERS[character])
		_rest(characters[character])

func show() -> void:
	centipede_still.visible = true
	for player in characters.values():
		player.visible = true
	idle_elapsed = 0

func hide() -> void:
	hint_step = NO_HINT
	for player in characters.values():
		_rest(player)
		player.visible = false
	_stop_sound(centipede)
	centipede.stop()
	centipede.visible = false
	centipede_still.visible = false

func add_spots() -> void:
	var hotspots = screen.hotspots
	hotspots.add_predicate(SPOT_MATTIE, screen.full_screen(), _hits.bind(screen.mattie))
	for slot in screen.shelf_books:
		hotspots.add_predicate(SPOT_STORY_BOOK + str(slot), screen.full_screen(), _hits.bind(screen.shelf_books[slot]))
	hotspots.add_predicate(CENTIPEDE, screen.full_screen(), func(point): return _hits(point, centipede_still) or _hits(point, centipede))
	for character in CHARACTERS:
		hotspots.add_predicate(character, screen.full_screen(), _hits.bind(characters[character]))

func on_hotspot(spot_name: String) -> bool:
	if spot_name == SPOT_MATTIE:
		screen.say_mattie_line()
	elif spot_name == CENTIPEDE or characters.has(spot_name):
		play_character(spot_name)
	else:
		return false
	return true

func play_character(character: String) -> void:
	if character == CENTIPEDE:
		if not centipede.playing:
			centipede.visible = true
			centipede.play_sequence(RrkAssets.LIBRARY_PICTURE_SEQUENCE)
		return
	var player: RrkAnimationPlayer = characters[character]
	if player.playing:
		return
	if character == CINDERELLA or character == HUCK_FINN:
		for other in [CINDERELLA, HUCK_FINN, GOOSE]:
			if characters[other].playing:
				_rest(characters[other])
	player.play_sequence(RrkAssets.LIBRARY_PICTURE_SEQUENCE)

func start_hints() -> void:
	hint_elapsed = 0
	hint_step = 0

func note_input() -> void:
	idle_elapsed = 0

func advance(milliseconds: int) -> void:
	if screen.phase != RrkCampLibraryScreen.Phase.SHELF:
		return
	_advance_hints(milliseconds)
	if screen.entering or screen.talker.active:
		idle_elapsed = 0
		return
	idle_elapsed += milliseconds
	if idle_elapsed >= RrkAssets.LIBRARY_IDLE_MS:
		idle_elapsed = 0
		remind(screen.rng.randi_range(0, REMINDER_COUNT - 1))

func remind(choice: int) -> void:
	match choice:
		0:
			screen.mattie.play_sequence(RrkAssets.LIBRARY_MATTIE_TAIL)
		1:
			play_character(CINDERELLA)
		2:
			play_character(GOOSE)
		3:
			play_character(CENTIPEDE)
		4:
			play_character(HUMPTY)
		5:
			screen.say_mattie_line()
		6:
			play_character(HUCK_FINN)

func advance_hover(milliseconds: int) -> void:
	var hovered = screen.hotspots.hover_name()
	if screen.hotspots.input_locked or hovered != _hovered:
		_hovered = hovered
		hover_elapsed = 0
		return
	if hovered == "" or hover_elapsed >= RrkAssets.LIBRARY_HOVER_MS:
		return
	hover_elapsed += milliseconds
	if hover_elapsed >= RrkAssets.LIBRARY_HOVER_MS:
		screen.say_hover_name(hovered)

func _advance_hints(milliseconds: int) -> void:
	if hint_step == NO_HINT:
		return
	hint_elapsed += milliseconds
	if hint_step == 0:
		if hint_elapsed >= RrkAssets.LIBRARY_HINT_MS:
			hint_elapsed = 0
			hint_step = 1
			screen.play_highlight(screen.book_highlight)
		return
	var wait = RrkAssets.LIBRARY_HINT_SECOND_MS if screen.rules.book_count() == 0 else RrkAssets.LIBRARY_HINT_SHELF_MS
	if hint_elapsed >= wait:
		hint_step = NO_HINT
		screen.play_highlight(screen.shelf_highlight)

func _rest(player: RrkAnimationPlayer) -> void:
	_stop_sound(player)
	RrkCampLibraryPages.place(player, RrkAssets.LIBRARY_PICTURE_SEQUENCE, 0)

func _stop_sound(player: RrkAnimationPlayer) -> void:
	if player.sound_handle != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(player.sound_handle)
		player.sound_handle = TlcSoundPool.NO_HANDLE

static func _hits(point: Vector2i, player: RrkAnimationPlayer) -> bool:
	return is_instance_valid(player) and player.visible and player.current_cel_pixel(Vector2(point))
