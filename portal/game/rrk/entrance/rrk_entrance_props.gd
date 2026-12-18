class_name RrkEntranceProps
extends RefCounted

const LENNY_SPOT = "lenny"
const CLOCK_SPOT = "clock"
const CLOCK_SEQUENCE = "Shine"
const LENNY_REST = "Rest"

var screen: RrkCampScreen = null
var props: Dictionary = {}
var clock: RrkAnimationPlayer = null
var lenny: RrkAnimationPlayer = null
var lenny_talker: RrkEntranceTalker = null
var _hover_handle = TlcSoundPool.NO_HANDLE

func build(owner_screen: RrkCampScreen, path: RrkEntrancePath) -> void:
	screen = owner_screen
	for prop in path.prop_table():
		var player = screen.load_sheet(prop.sheet, prop.layer)
		_still(player, prop.sequence)
		props[prop.name] = {"player": player, "sequence": prop.sequence}
		_add_spot(prop.name, player)
	lenny = screen.load_sheet(path.lenny_sheet(), path.default_layer())
	lenny.play_sequence(LENNY_REST)
	lenny_talker = RrkEntranceTalker.new(screen, lenny)
	_add_spot(LENNY_SPOT, lenny)
	if path.clock_sheet() != "":
		clock = screen.load_sheet(path.clock_sheet(), path.clock_layer())
		_still(clock, CLOCK_SEQUENCE)
		_add_spot(CLOCK_SPOT, clock)

func press(prop_name: String) -> void:
	var prop: Dictionary = props[prop_name]
	prop.player.play_sequence(prop.sequence)

func shine_clock() -> void:
	if clock != null:
		clock.play_sequence(CLOCK_SEQUENCE)

func hover_clock(clip: String) -> void:
	if _hover_handle != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(_hover_handle)
	_hover_handle = screen.play_clip(clip)

func click_lenny() -> void:
	var session = screen.session()
	var position = session.lenny_next(session.trivia_limit())
	if position >= 1:
		lenny_talker.say(RrkAssets.lenny_trivia_sound(position - 1))

func is_lenny_busy() -> bool:
	return lenny_talker.active

func stop_lenny() -> void:
	lenny_talker.stop()

func _still(player: RrkAnimationPlayer, sequence_name: String) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _add_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	screen.hotspots.add_rect(spot_name, Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size))
