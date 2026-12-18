class_name RrkKeyGateRules
extends RefCounted

const SHAPE_COUNT = 4
const COLOR_COUNT = 6
const TIER_TWO_ABOVE = 5
const TIER_ONE_KEYS = 3
const TIER_TWO_KEYS = 4
const PALETTE_ENTRY_BYTES = 3

enum Result { SOLVED, SHAPE_ONLY, COLOR_ONLY, NEITHER }

var key_count = TIER_ONE_KEYS
var shapes: Array[int] = []
var colors: Array[int] = []
var target = 0

static func create(supply_count: int, rng: RandomNumberGenerator) -> RrkKeyGateRules:
	var rules = RrkKeyGateRules.new()
	rules.key_count = TIER_TWO_KEYS if supply_count > TIER_TWO_ABOVE else TIER_ONE_KEYS
	var open_shapes = range(SHAPE_COUNT)
	var open_colors = range(COLOR_COUNT)
	for ii in rules.key_count:
		rules.shapes.append(open_shapes.pop_at(rng.randi_range(0, open_shapes.size() - 1)))
		rules.colors.append(open_colors.pop_at(rng.randi_range(0, open_colors.size() - 1)))
	rules.target = rng.randi_range(0, rules.key_count - 1)
	if rules.key_count == TIER_TWO_KEYS:
		var others = range(rules.key_count)
		others.erase(rules.target)
		var shape_key: int = others.pop_at(rng.randi_range(0, others.size() - 1))
		var color_key: int = others.pop_at(rng.randi_range(0, others.size() - 1))
		rules.shapes[shape_key] = rules.target_shape()
		rules.colors[color_key] = rules.target_color()
	else:
		rules.colors.fill(rules.target_color())
	return rules

static func key_cel(shape: int, color: int) -> int:
	return RrkAssets.P1_GATEWAY_KEY_CEL_FIRST[shape] + color

static func lock_palette(palette_bytes: PackedByteArray, color: int) -> PackedByteArray:
	var patched = palette_bytes.duplicate()
	var source: int = RrkAssets.P1_GATEWAY_LOCK_PALETTE_SOURCES[color] * PALETTE_ENTRY_BYTES
	var destination = RrkAssets.P1_GATEWAY_LOCK_PALETTE_FIRST * PALETTE_ENTRY_BYTES
	for ii in RrkAssets.P1_GATEWAY_LOCK_PALETTE_COUNT * PALETTE_ENTRY_BYTES:
		patched[destination + ii] = palette_bytes[source + ii]
	return patched

func target_shape() -> int:
	return shapes[target]

func target_color() -> int:
	return colors[target]

func judge(key_index: int) -> Result:
	var shape_matches = shapes[key_index] == target_shape()
	var color_matches = colors[key_index] == target_color()
	if shape_matches and color_matches:
		return Result.SOLVED
	if shape_matches:
		return Result.SHAPE_ONLY
	if color_matches:
		return Result.COLOR_ONLY
	return Result.NEITHER
