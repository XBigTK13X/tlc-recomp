class_name RrsSkillwayBars
extends RefCounted

const TURN_SHIFT = 8
const TURN_SHIFT_LOW = 12
const POLE_RETURN_OFFSET = 34
const POLE_RETURN_HEIGHT = 182
const DROP_ABOVE_FLOOR = 262

var movement: RrsSkillwayMovement
var swing_sheets: Array = []

func _init(owner: RrsSkillwayMovement) -> void:
	movement = owner
	swing_sheets = [RrsAssets.SAM_SKILLWAY_SWING_FIRST, RrsAssets.SAM_SKILLWAY_SWING_SECOND]

func choose_swing() -> void:
	var moving = movement
	var best_row = -1
	swing_sheets = [RrsAssets.SAM_SKILLWAY_SWING_FIRST, RrsAssets.SAM_SKILLWAY_SWING_SECOND]
	for index in moving.regions.rows.size():
		var row = moving.regions.rows[index]
		if int(row.number) != RrsAssets.SKILLWAY_REGION_FLOOR_LOWER:
			continue
		var row_index = row.get("row", index)
		if row_index > best_row:
			best_row = row_index
			swing_sheets = [RrsAssets.SAM_SKILLWAY_SWING_LOW_FIRST, RrsAssets.SAM_SKILLWAY_SWING_LOW_SECOND]
	for prop in moving.props.list:
		var pair = _pair_of(prop.number)
		if pair.is_empty() or prop.row <= best_row:
			continue
		best_row = prop.row
		swing_sheets = pair

func swing(left: bool, with_reach: bool) -> void:
	var moving = movement
	var shift = TURN_SHIFT_LOW if moving.regions.has(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER) else TURN_SHIFT
	if moving.figure.faces_left != left:
		moving.turn_to(left)
		moving.figure.shift(Vector2i(shift if left else -shift, 0))
	if moving.touching(RrsAssets.SKILLWAY_REGION_OBSTACLE):
		var obstacle = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_OBSTACLE)
		var body = moving.sam()
		var beyond = obstacle.position.x < body.position.x if left else obstacle.end.x > body.end.x
		if beyond and drop():
			return
	var sheet = swing_sheets[moving.hand]
	moving.hand = 1 - moving.hand
	moving.reach_counts = with_reach
	moving.reach_right = not left
	moving.figure.start(sheet)

func drop() -> bool:
	var moving = movement
	if moving.touching(RrsAssets.SKILLWAY_REGION_NO_DROP):
		return false
	if moving.touching(RrsAssets.SKILLWAY_REGION_POLE_BAR):
		_return_to_pole()
		return true
	moving.mode = RrsSkillwayMovement.Mode.GROUND
	moving.level = 1
	moving.figure.start(RrsAssets.SAM_SKILLWAY_DROP)
	if moving.regions.has(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER):
		moving.level = 0
		var floor_top = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER).position.y
		var delta = floor_top - DROP_ABOVE_FLOOR - moving.figure.bounds().position.y
		moving.figure.shift(Vector2i(0, delta))
		moving.drop_ground = true
	return true

func _return_to_pole() -> void:
	var moving = movement
	var bar = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_POLE_BAR)
	var pole = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_POLE_STANDING)
	moving.mode = RrsSkillwayMovement.Mode.CLIMB
	moving.kind = RrsSkillwayMovement.Kind.POLE
	moving.figure.turn(bar.end.x > pole.end.x)
	var place = Vector2i(moving.center_x(pole) - POLE_RETURN_OFFSET, POLE_RETURN_HEIGHT)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_HOLD_POLE, place)

func _pair_of(number: int) -> Array:
	if number == RrsAssets.SKILLWAY_PROP_RING or number == RrsAssets.SKILLWAY_PROP_RING_SECOND or number == RrsAssets.SKILLWAY_PROP_RING_THIRD:
		return [RrsAssets.SAM_SKILLWAY_SWING_RING_FIRST, RrsAssets.SAM_SKILLWAY_SWING_RING_SECOND]
	if number == RrsAssets.SKILLWAY_PROP_TROLLEY:
		return [RrsAssets.SAM_SKILLWAY_RIDE_TROLLEY, RrsAssets.SAM_SKILLWAY_RIDE_TROLLEY]
	if number == RrsAssets.SKILLWAY_PROP_HOOK or number == RrsAssets.SKILLWAY_PROP_HOOK_SECOND:
		return [RrsAssets.SAM_SKILLWAY_SLIDE, RrsAssets.SAM_SKILLWAY_SLIDE]
	return []
