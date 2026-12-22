class_name RrkCanoeMatchCards
extends RefCounted

const Category = RrkCanoeMatchRules.Category

const SPOT_PREFIX = "tarp_"
const OPEN_PREFIX = "Up"
const CLOSE_PREFIX = "Down"
const ROW_COUNT = 5
const DIGIT_COUNT = 10
const DOUBLE_LEVEL = 2
const MIXED_CASE_LEVEL = 3
const WORD_LEVEL = 4

var screen: RrkCampScreen = null
var tarps: Array = []
var pictures: Array = []
var card_round: RrkCanoeMatchRound = null

static func spot(cell: int) -> String:
	return SPOT_PREFIX + str(cell)

static func picture_plan(table: Dictionary, round_data: RrkCanoeMatchRound, cell: int) -> Array:
	var card = round_data.cards[cell]
	var doubled = round_data.level >= DOUBLE_LEVEL
	match round_data.category:
		Category.SHAPES:
			var plan: Array = []
			var columns = ["shapes_back", "shapes_front"] if doubled else ["shapes_single"]
			for ii in columns.size():
				var item: int = card.first if ii == 0 else card.second
				var shape = item % RrkCanoeMatchDealer.SHAPE_KINDS
				plan.append(_entry(table, RrkAssets.CANOE_MATCH_SHAPES, item, columns[ii], "shapes", shape, cell))
			return plan
		Category.OBJECTS:
			var plan: Array = []
			var columns = ["objects_back", "objects_front"] if doubled else ["objects_single"]
			for ii in columns.size():
				var item: int = card.first if ii == 0 else card.second
				var frame = int(table.object_remap[item])
				plan.append(_entry(table, RrkAssets.CANOE_MATCH_OBJECTS, frame, columns[ii], "objects", frame, cell))
			return plan
		Category.LETTERS:
			var worded = round_data.level >= WORD_LEVEL
			var kind = "words" if worded else "letters"
			var sheets = RrkAssets.CANOE_MATCH_WORDS if worded else RrkAssets.CANOE_MATCH_LETTERS
			return [_entry(table, sheets[round_data.color], card.first, kind, kind, card.first, cell)]
	var sheet: String = RrkAssets.CANOE_MATCH_NUMBERS[round_data.color]
	if not doubled:
		return [_digit_entry(table, sheet, card.first, "numbers_single", cell)]
	var digits: Array = []
	var tens: int = card.first / DIGIT_COUNT
	if tens > 0:
		digits.append(_digit_entry(table, sheet, tens, "numbers_tens", cell))
	digits.append(_digit_entry(table, sheet, card.first % DIGIT_COUNT, "numbers_ones", cell))
	return digits

static func name_sounds(round_data: RrkCanoeMatchRound, cell: int) -> Array:
	var card = round_data.cards[cell]
	var numbers: Array = []
	match round_data.category:
		Category.SHAPES:
			numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_SHAPES + card.first]
			if round_data.level >= DOUBLE_LEVEL:
				numbers.append(RrkAssets.CANOE_MATCH_ACT_SOUND_SHAPES + card.second)
		Category.OBJECTS:
			numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_OBJECTS + card.first]
			if round_data.level >= DOUBLE_LEVEL:
				numbers.append(RrkAssets.CANOE_MATCH_ACT_SOUND_OBJECTS + card.second)
		Category.NUMBERS:
			numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_NUMBERS + card.first - 1]
		_:
			if round_data.level >= WORD_LEVEL:
				numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_WORDS + card.first]
			elif round_data.level == MIXED_CASE_LEVEL:
				numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_LOUD_LETTERS + card.first % RrkCanoeMatchDealer.LETTER_COUNT]
			else:
				numbers = [RrkAssets.CANOE_MATCH_ACT_SOUND_LETTERS + card.first]
	return numbers.map(func(number): return RrkAssets.key(RrkAssets.CANOE_MATCH_LIBRARY, number))

static func _entry(table: Dictionary, sheet: String, frame: int, column: String, kind: String, offset_index: int, cell: int) -> Dictionary:
	var offsets: Dictionary = table.offsets[kind]
	var position = Vector2i(int(table.column_x[column][cell]) + int(offsets.x[offset_index]), int(table.row_y[cell]) + int(offsets.y[offset_index]))
	return {"sheet": sheet, "frame": frame, "position": position}

static func _digit_entry(table: Dictionary, sheet: String, digit: int, column: String, cell: int) -> Dictionary:
	var frame = (digit + DIGIT_COUNT - 1) % DIGIT_COUNT
	var position = Vector2i(int(table.column_x[column][cell]) + int(table.offsets.numbers.x[frame]), int(table.row_y[cell]) + RrkAssets.CANOE_MATCH_NUMBER_DROP)
	return {"sheet": sheet, "frame": frame, "position": position}

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen
	for cell in RrkCanoeMatchRules.CARD_COUNT:
		var tarp = screen.load_sheet(RrkAssets.CANOE_MATCH_TARPS, RrkAssets.CANOE_MATCH_TARP_LAYER - cell % ROW_COUNT)
		tarps.append(tarp)
		pictures.append([])
		_rest(cell)
		screen.hotspots.add_rect(spot(cell), Rect2i(tarp.cel_origin, tarp.cel_regions[tarp.current_cel].size))

func deal(table: Dictionary, round_data: RrkCanoeMatchRound) -> void:
	card_round = round_data
	for cell in tarps.size():
		_rest(cell)
		screen.hotspots.set_enabled(spot(cell), true)
		_free_pictures(cell)
		var plan = picture_plan(table, round_data, cell)
		for ii in plan.size():
			var layer = RrkAssets.CANOE_MATCH_BACK_PICTURE_LAYER if ii == 0 else RrkAssets.CANOE_MATCH_FRONT_PICTURE_LAYER
			var picture = screen.load_sheet(plan[ii].sheet, layer)
			picture.set_placed_position(plan[ii].position)
			picture.show_cel(plan[ii].frame)
			pictures[cell].append(picture)

func open(cell: int) -> void:
	screen.hotspots.set_enabled(spot(cell), false)
	tarps[cell].play_sequence(OPEN_PREFIX + str(cell + 1))

func close(cell: int) -> void:
	screen.hotspots.set_enabled(spot(cell), true)
	tarps[cell].play_sequence(CLOSE_PREFIX + str(cell + 1))

func hide_pictures(cells: Array) -> void:
	for cell in cells:
		for picture in pictures[cell]:
			picture.visible = false

func _rest(cell: int) -> void:
	var placement: Dictionary = tarps[cell].sequences[OPEN_PREFIX + str(cell + 1)].placements[0]
	tarps[cell].set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	tarps[cell].show_cel(int(placement.frame))

func _free_pictures(cell: int) -> void:
	for picture in pictures[cell]:
		screen.players.erase(picture)
		picture.get_parent().remove_child(picture)
		picture.queue_free()
	pictures[cell].clear()
