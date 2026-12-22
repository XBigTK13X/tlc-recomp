class_name RrkBonusCut
extends RefCounted

const ANIMATE_SEQUENCE = "Animate"
const SPIKE_PREFIX = "Found"
const SPIKE_PICTURES = [0, 1, 2, 3, 2, 4]

var screen: RrkCampScreen = null
var background = ""
var mouth_key = ""
var eyes_key = ""
var mouth_position: Variant = null
var eyes_position: Variant = null
var layer = 0
var mouth: RrkAnimationPlayer = null
var eyes: RrkAnimationPlayer = null
var spike: RrkAnimationPlayer = null
var active = false
var _done: Callable = Callable()

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func begin(done: Callable) -> void:
	active = true
	_done = done
	screen.cover_scene(background, background)
	mouth = _animate(mouth_key, mouth_position)
	mouth.sequence_finished.connect(_on_mouth_finished)
	eyes = _animate(eyes_key, eyes_position)
	mouth.play_sequence(ANIMATE_SEQUENCE)
	eyes.play_sequence(ANIMATE_SEQUENCE)

func found_sequence() -> String:
	var owned = 0
	for path_number in range(1, RrkAssets.PATH_COUNT + 1):
		if screen.session().bonus(path_number) > 0:
			owned += 1
	return SPIKE_PREFIX + str(SPIKE_PICTURES[clampi(owned, 1, SPIKE_PICTURES.size() - 1)])

func clear() -> void:
	for player in [mouth, eyes, spike]:
		screen.free_player(player)
	mouth = null
	eyes = null
	spike = null
	if active:
		active = false
		screen.uncover_scene()
	_done = Callable()

func _animate(sheet_key: String, position: Variant) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	if position != null:
		player.set_placed_position(position)
	return player

func _on_mouth_finished(_sequence_name: String) -> void:
	mouth.visible = false
	eyes.visible = false
	screen.show_scene(RrkAssets.CAMP_COMMON_PALETTE, RrkAssets.CAMP_COMMON_BACKGROUND)
	spike = screen.load_sheet(RrkAssets.CAMP_COMMON_SPIKE_SHEET, layer)
	spike.sequence_finished.connect(_on_spike_finished)
	spike.play_sequence(found_sequence())

func _on_spike_finished(_sequence_name: String) -> void:
	var done = _done
	clear()
	done.call()
