class_name RrkLadderGateRules
extends RefCounted

enum Move { UP, DOWN, LEFT, RIGHT }
enum Feedback { SOLVED, CLOSER, TOO_HIGH, TOO_LOW, HEIGHT_RIGHT, POSITION_RIGHT, PASSED }

const HEIGHT_COUNT = 4
const POSITION_COUNT = 5
const TARGET_HEIGHT = 2
const TARGET_POSITION = 3
const TIER_TWO_ABOVE = 5
const START_HEIGHTS = [0, 1, 3, 3]

var two_axis = false
var height = 0
var position = TARGET_POSITION

static func create(supply_count: int, rng: RandomNumberGenerator) -> RrkLadderGateRules:
	var rules = RrkLadderGateRules.new()
	rules.two_axis = supply_count > TIER_TWO_ABOVE
	rules.height = START_HEIGHTS[rng.randi_range(0, START_HEIGHTS.size() - 1)]
	if rules.two_axis:
		rules.position = rng.randi_range(1, POSITION_COUNT)
	return rules

static func ladder_x(ladder_position: int) -> int:
	return RrkAssets.P4_GATEWAY_LADDER_X[ladder_position - 1]

func allows(move_kind: Move) -> bool:
	return two_axis or move_kind == Move.UP or move_kind == Move.DOWN

func move(direction: Move) -> Feedback:
	match direction:
		Move.UP:
			height = mini(height + 1, HEIGHT_COUNT - 1)
		Move.DOWN:
			height = maxi(height - 1, 0)
		Move.LEFT:
			position = maxi(position - 1, 1)
		Move.RIGHT:
			position = mini(position + 1, POSITION_COUNT)
	if is_solved():
		return Feedback.SOLVED
	match direction:
		Move.UP:
			if height < TARGET_HEIGHT:
				return Feedback.CLOSER
			return Feedback.HEIGHT_RIGHT if height == TARGET_HEIGHT else Feedback.TOO_HIGH
		Move.DOWN:
			return Feedback.TOO_LOW if height < TARGET_HEIGHT else Feedback.HEIGHT_RIGHT
	if position == TARGET_POSITION:
		return Feedback.POSITION_RIGHT
	var approaching = position < TARGET_POSITION if direction == Move.RIGHT else position > TARGET_POSITION
	return Feedback.CLOSER if approaching else Feedback.PASSED

func is_solved() -> bool:
	return height == TARGET_HEIGHT and position == TARGET_POSITION
