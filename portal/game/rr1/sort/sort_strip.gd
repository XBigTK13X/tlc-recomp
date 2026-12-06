extends RefCounted

const TILE_SPOT_PREFIX = "tile_"

var screen = null
var waiting = false
var letters: Array[String] = []
var tile_outline: TlcInkRect = null

func is_tile_spot(spot_name: String) -> bool:
	return spot_name.begins_with(TILE_SPOT_PREFIX)

func tile_index_of(spot_name: String) -> int:
	return int(spot_name.trim_prefix(TILE_SPOT_PREFIX))

func open() -> void:
	if screen.level >= SortRules.LEVEL_COUNT:
		return
	screen.phase = screen.Phase.STRIP
	waiting = false
	screen.set_base_spots(false, screen.STRIP_KEPT_SPOTS)
	var banner = screen.board.banner(screen.level)
	banner.play(Rr1Assets.SheetTrack.FIRST)
	screen.board.go_off()
	if not await screen.sequence.until_held(banner) or screen.phase != screen.Phase.STRIP:
		return
	letters = SortRules.letters_for_strip(screen.level, screen.module.sort_masks())
	for ii in letters.size():
		screen.hotspots.add_rect(TILE_SPOT_PREFIX + str(ii), tile_rect(ii))
	waiting = true

func tile_rect(tile_index: int) -> Rect2i:
	var level_index = screen.level - 1
	var tile_position = Vector2i(Rr1Assets.SORT_STRIP_X[level_index] + Rr1Assets.SORT_STRIP_STEP[level_index] * tile_index, Rr1Assets.SORT_STRIP_Y)
	return Rect2i(tile_position, Rr1Assets.SORT_STRIP_TILE_SIZE)

func tile_count() -> int:
	var count = 0
	while screen.hotspots.has_spot(TILE_SPOT_PREFIX + str(count)):
		count += 1
	return count

func _remove_tiles() -> void:
	for ii in letters.size():
		screen.hotspots.remove(TILE_SPOT_PREFIX + str(ii))

func pick(tile_index: int) -> void:
	if not waiting or tile_index < 0 or tile_index >= letters.size():
		return
	waiting = false
	var letter = letters[tile_index]
	_remove_tiles()
	letters.clear()
	tile_outline = screen.board.add_ink_rect(tile_rect(tile_index), Rr1Assets.SORT_HIGHLIGHT_INK, false)
	var banner = screen.board.banner(screen.level)
	banner.resume()
	var token = screen.generation
	await screen.sequence.until_finished(banner)
	if not screen.is_current(token):
		return
	screen.board.remove_ink_rect(tile_outline)
	tile_outline = null
	screen.set_base_spots(true)
	screen.chosen_letter = letter
	screen.rules.choose_letter(letter, screen.stage.random)
	screen.phase = screen.Phase.IDLE
	await screen.round_flow.run_go()

func close() -> void:
	if screen.phase != screen.Phase.STRIP and letters.is_empty():
		return
	waiting = false
	_remove_tiles()
	letters.clear()
	screen.board.remove_ink_rect(tile_outline)
	tile_outline = null
	screen.board.banner(screen.level).hide_actor()
	screen.set_base_spots(true)
	if screen.phase == screen.Phase.STRIP:
		screen.phase = screen.Phase.IDLE
