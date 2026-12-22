class_name RrkEntranceProps
extends RefCounted

const LENNY_SPOT = "lenny"
const CLOCK_SPOT = "clock"

var screen: RrkCampScreen = null
var restarts = true
var lenny_limit = 0
var clock_sequence = ""
var props: Dictionary = {}
var clock: RrkAnimationPlayer = null
var lenny: RrkAnimationPlayer = null
var lenny_talker: RrkEntranceTalker = null
var _hover_handle = TlcSoundPool.NO_HANDLE

func build(owner_screen: RrkCampScreen, path: RrkEntrancePath) -> void:
	screen = owner_screen
	restarts = path.props_restart()
	lenny_limit = path.lenny_limit()
	clock_sequence = path.clock_sequence()
	for prop in path.prop_table():
		var takes: Array = []
		for take in [prop] + prop.get("alternates", []):
			var player = screen.load_sheet(take.sheet, take.get("layer", prop.layer))
			_still(player, take.sequence)
			player.visible = takes.is_empty()
			takes.append({"player": player, "sequence": take.sequence})
		props[prop.name] = {"player": takes[0].player, "takes": takes, "played": -1}
		_add_spot(prop.name, takes[0].player)
	lenny = screen.load_sheet(path.lenny_sheet(), path.lenny_layer())
	lenny.play_sequence(path.lenny_rest())
	lenny_talker = RrkEntranceTalker.new(screen, lenny, RrkEntranceTalker.TALK, path.lenny_rest(), path.lenny_start())
	_add_spot(LENNY_SPOT, lenny)
	if path.clock_sheet() != "":
		clock = screen.load_sheet(path.clock_sheet(), path.clock_layer())
		_still(clock, clock_sequence)
		_add_spot(CLOCK_SPOT, clock)

func press(prop_name: String) -> void:
	var prop: Dictionary = props[prop_name]
	if not restarts and prop.player.playing:
		return
	prop.played = (prop.played + 1) % prop.takes.size()
	var take: Dictionary = prop.takes[prop.played]
	prop.player.visible = false
	prop.player = take.player
	prop.player.visible = true
	prop.player.play_sequence(take.sequence)

func shine_clock() -> void:
	if clock != null:
		clock.play_sequence(clock_sequence)

func hover_clock(clip: String) -> void:
	if _hover_handle != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(_hover_handle)
	_hover_handle = screen.play_clip(clip)

func click_lenny() -> void:
	var session = screen.session()
	var position = session.lenny_next(lenny_limit)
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
