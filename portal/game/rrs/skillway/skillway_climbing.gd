class_name RrsSkillwayClimbing
extends RefCounted

const ROPE_TOP = 60
const POLE_TOP = 100
const BOTTOM_LIMIT = 360
const FLOOR_SHIFT = 480
const HATCH_INSET = 20
const ROPE_OFFSET_RIGHT = 80
const POLE_OFFSET_LEFT = 10
const POLE_OFFSET_RIGHT = 98
const POLE_BOTTOM_CHECK = 470
const POLE_BOTTOM_EXTRA = 40
const POLE_STAY_BOTTOM = 960
const FLOOR_ABOVE_GROUND = 131
const BAR_GRAB_RIGHT = 30
const BAR_GRAB_LEFT = 40
const BAR_ABOVE = 25
const MAX_RIGHT_EDGE = 639

var movement: RrsSkillwayMovement

func _init(owner: RrsSkillwayMovement) -> void:
	movement = owner

func sheets_for(kind: int) -> Dictionary:
	if kind == RrsSkillwayMovement.Kind.POLE:
		return {
			"hold": RrsAssets.SAM_SKILLWAY_HOLD_POLE,
			"up": RrsAssets.SAM_SKILLWAY_CLIMB_POLE_UP,
			"down": RrsAssets.SAM_SKILLWAY_CLIMB_POLE_DOWN,
			"off": RrsAssets.SAM_SKILLWAY_STEP_OFF_POLE,
		}
	if kind == RrsSkillwayMovement.Kind.WIDE_ROPE:
		return {
			"hold": RrsAssets.SAM_SKILLWAY_HOLD_ROPE,
			"up": RrsAssets.SAM_SKILLWAY_CLIMB_WIDE_UP,
			"down": RrsAssets.SAM_SKILLWAY_CLIMB_WIDE_DOWN,
			"off": RrsAssets.SAM_SKILLWAY_STEP_OFF_ROPE,
		}
	return {
		"hold": RrsAssets.SAM_SKILLWAY_HOLD_ROPE,
		"up": RrsAssets.SAM_SKILLWAY_CLIMB_ROPE_UP,
		"down": RrsAssets.SAM_SKILLWAY_CLIMB_ROPE_DOWN,
		"off": RrsAssets.SAM_SKILLWAY_STEP_OFF_ROPE,
	}

func not_behind(rectangle: Rect2i) -> bool:
	var body = movement.sam()
	if movement.figure.faces_left:
		return not (body.position.x < rectangle.position.x and body.end.x < rectangle.end.x)
	return not (body.position.x > rectangle.position.x and body.end.x > rectangle.end.x)

func rope_x(rectangle: Rect2i) -> int:
	var center = movement.center_x(rectangle)
	return center if movement.figure.faces_left else center - ROPE_OFFSET_RIGHT

func pole_x(rectangle: Rect2i) -> int:
	var center = movement.center_x(rectangle)
	return center + POLE_OFFSET_LEFT if movement.figure.faces_left else center - POLE_OFFSET_RIGHT

func enter_rope() -> bool:
	var moving = movement
	var order = [
		RrsAssets.SKILLWAY_REGION_ROPE_EXIT,
		RrsAssets.SKILLWAY_REGION_ROPE_WIDE,
		RrsAssets.SKILLWAY_REGION_ROPE,
	]
	for number in order:
		if not moving.touching(number):
			continue
		var rectangle = moving.rectangle_of(number)
		if not not_behind(rectangle):
			return false
		var wide = number == RrsAssets.SKILLWAY_REGION_ROPE_WIDE
		_begin(RrsSkillwayMovement.Kind.WIDE_ROPE if wide else RrsSkillwayMovement.Kind.ROPE)
		moving.figure.start(RrsAssets.SAM_SKILLWAY_ENTER_ROPE, Vector2i(rope_x(rectangle), moving.ground))
		return true
	return false

func enter_pole() -> bool:
	var moving = movement
	var number = RrsAssets.SKILLWAY_REGION_POLE
	if not moving.regions.has(number):
		number = RrsAssets.SKILLWAY_REGION_POLE_STANDING
	if not moving.touching(number):
		return false
	var rectangle = moving.rectangle_of(number)
	if not not_behind(rectangle):
		return false
	_begin(RrsSkillwayMovement.Kind.POLE)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_ENTER_POLE, Vector2i(pole_x(rectangle), moving.ground))
	return true

func enter_from_above(pole: bool) -> bool:
	var moving = movement
	if not moving.change_picture(moving.picture - 4):
		return false
	moving.ground = RrsSkillwayMovement.START_GROUND
	moving.level = 0
	moving.pause_steps = RrsSkillwayMovement.PAUSE_LONG
	moving.inside = true
	var region_number = RrsAssets.SKILLWAY_REGION_POLE if pole else RrsAssets.SKILLWAY_REGION_ROPE
	var rectangle = moving.rectangle_of(region_number)
	if pole:
		_begin(RrsSkillwayMovement.Kind.POLE)
		moving.figure.start(RrsAssets.SAM_SKILLWAY_ENTER_POLE_ABOVE, Vector2i(pole_x(rectangle), moving.ground))
	else:
		_begin(RrsSkillwayMovement.Kind.ROPE)
		moving.figure.start(RrsAssets.SAM_SKILLWAY_ENTER_ROPE_ABOVE, Vector2i(rope_x(rectangle), moving.ground))
	return true

func climb_region(body: Rect2i) -> Dictionary:
	var moving = movement
	var order = [RrsAssets.SKILLWAY_REGION_ROPE_EXIT, RrsAssets.SKILLWAY_REGION_ROPE, RrsAssets.SKILLWAY_REGION_ROPE_WIDE]
	if moving.kind == RrsSkillwayMovement.Kind.POLE:
		var number = RrsAssets.SKILLWAY_REGION_POLE
		if not moving.regions.has(number):
			number = RrsAssets.SKILLWAY_REGION_POLE_STANDING
		order = [number]
	for number in order:
		if moving.regions.touching(number, body):
			return moving.regions.find(number, body, moving.figure.faces_left)
	for number in order:
		if moving.regions.has(number):
			return moving.regions.find(number, body, moving.figure.faces_left)
	return {}

func decide(space: bool) -> void:
	var moving = movement
	if space:
		_reach()
		return
	var sides = moving.held_left or moving.held_right
	if moving.held_up and not sides:
		moving.pressed_up.emit()
		_climb_up()
	elif moving.held_down and not sides:
		_climb_down()
	elif moving.held_left != moving.held_right:
		_cross(moving.held_left)

func top_test() -> void:
	var moving = movement
	if moving.mode != RrsSkillwayMovement.Mode.CLIMB:
		return
	var limit = ROPE_TOP if moving.kind == RrsSkillwayMovement.Kind.ROPE else POLE_TOP
	if moving.sam().end.y >= limit:
		return
	if moving.regions.has(RrsAssets.SKILLWAY_REGION_ROPE_EXIT):
		moving.finish_room()
		return
	var was_pole = moving.kind == RrsSkillwayMovement.Kind.POLE
	if not moving.change_picture(moving.picture + 4):
		return
	moving.pause_steps = RrsSkillwayMovement.PAUSE_LONG
	moving.inside = true
	var has_floor = moving.regions.has(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER)
	if was_pole and has_floor and not moving.regions.has(RrsAssets.SKILLWAY_REGION_HATCH_POLE):
		moving.figure.shift(Vector2i(0, FLOOR_SHIFT))
		return
	moving.mode = RrsSkillwayMovement.Mode.GROUND
	moving.kind = RrsSkillwayMovement.Kind.NONE
	moving.level = 0
	if has_floor:
		moving.ground = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER).position.y - FLOOR_ABOVE_GROUND
	moving.figure.stand_from_move(moving.ground)
	if has_floor:
		moving.figure.turn(not moving.figure.faces_left)
	_place_beside_hatch()

func bottom_test() -> void:
	var moving = movement
	var figure = moving.figure
	if moving.mode != RrsSkillwayMovement.Mode.CLIMB or figure.sheet != sheets_for(moving.kind).down:
		return
	if figure.last_event != RrsSkillwayFigure.FIRST_EVENT or moving.sam().position.y <= BOTTOM_LIMIT:
		return
	if moving.pictures.has(moving.picture - 4) and moving.change_picture(moving.picture - 4):
		moving.pause_steps = RrsSkillwayMovement.PAUSE_LONG
		figure.shift(Vector2i(0, -FLOOR_SHIFT))

func handoff(current: int, next: int) -> int:
	var moving = movement
	if moving.mode != RrsSkillwayMovement.Mode.CLIMB or moving.kind == RrsSkillwayMovement.Kind.WIDE_ROPE:
		return next
	var sheets = sheets_for(moving.kind)
	if next != sheets.hold or moving.held_left or moving.held_right:
		return next
	if moving.held_up and can_climb_up(moving.figure.next_rest_rectangle()):
		moving.figure.skip_fresh_once = true
		return sheets.up
	if moving.held_down:
		var choice = down_choice(moving.figure.next_rest_rectangle())
		if choice == "down":
			moving.figure.skip_fresh_once = true
			return sheets.down
		if choice == "off":
			moving.figure.skip_fresh_once = true
			_leave_rope()
			return sheets.off
	return next

func can_climb_up(body: Rect2i) -> bool:
	var found = climb_region(body)
	if found.is_empty() or not found.overlaps:
		return false
	return found.rectangle.position.y < body.position.y

func down_choice(body: Rect2i) -> String:
	var moving = movement
	var found = climb_region(body)
	var overlapping = not found.is_empty() and found.overlaps
	var bottom = 0 if found.is_empty() else found.rectangle.end.y
	if moving.kind == RrsSkillwayMovement.Kind.POLE and bottom > POLE_BOTTOM_CHECK:
		bottom += POLE_BOTTOM_EXTRA
	if not overlapping or body.end.y <= bottom:
		return "down"
	if moving.kind == RrsSkillwayMovement.Kind.POLE and moving.regions.has(RrsAssets.SKILLWAY_REGION_NO_LEAP) and bottom < POLE_STAY_BOTTOM:
		return "stay"
	return "off"

func _begin(new_kind: int) -> void:
	movement.mode = RrsSkillwayMovement.Mode.CLIMB
	movement.kind = new_kind
	movement.walking = false

func _leave_rope() -> void:
	movement.mode = RrsSkillwayMovement.Mode.GROUND
	movement.kind = RrsSkillwayMovement.Kind.NONE
	movement.level = 0
	movement.pause_steps = RrsSkillwayMovement.PAUSE_LONG

func _reach() -> void:
	var moving = movement
	var pole = moving.kind == RrsSkillwayMovement.Kind.POLE
	var to_right = moving.held_right
	var same_side = to_right == (not moving.figure.faces_left)
	var sheet = 0
	if pole:
		sheet = RrsAssets.SAM_SKILLWAY_REACH_POLE_FACING if same_side else RrsAssets.SAM_SKILLWAY_REACH_POLE_OTHER
	else:
		sheet = RrsAssets.SAM_SKILLWAY_REACH_ROPE_FACING if same_side else RrsAssets.SAM_SKILLWAY_REACH_ROPE_OTHER
	moving.reach_counts = true
	moving.reach_right = to_right
	moving.figure.start(sheet)

func _climb_up() -> void:
	if not can_climb_up(movement.sam()):
		return
	var moving = movement
	if moving.kind == RrsSkillwayMovement.Kind.WIDE_ROPE:
		moving.play(RrsAssets.SKILLWAY_CLIMB_WIDE_SOUND)
	moving.figure.start(sheets_for(moving.kind).up)

func _climb_down() -> void:
	var moving = movement
	var sheets = sheets_for(moving.kind)
	var choice = down_choice(moving.sam())
	if choice == "stay":
		return
	if choice == "off":
		_leave_rope()
		moving.figure.start(sheets.off)
		return
	if moving.kind == RrsSkillwayMovement.Kind.WIDE_ROPE:
		moving.play(RrsAssets.SKILLWAY_CLIMB_WIDE_SOUND)
	moving.figure.start(sheets.down)

func _cross(left: bool) -> void:
	var moving = movement
	if moving.kind != RrsSkillwayMovement.Kind.POLE:
		return
	if moving.touching(RrsAssets.SKILLWAY_REGION_POLE_BAR) and _grab_bar(left):
		return
	var number = RrsAssets.SKILLWAY_REGION_NO_LEAP if left else RrsAssets.SKILLWAY_REGION_NO_DROP
	var found = moving.regions.find(number, moving.sam(), moving.figure.faces_left)
	var pole = moving.regions.find(RrsAssets.SKILLWAY_REGION_POLE_STANDING, moving.sam(), moving.figure.faces_left)
	if found.is_empty() or pole.is_empty():
		return
	var rectangle: Rect2i = found.rectangle
	var body = moving.sam()
	if not (rectangle.position.y < body.position.y and body.position.y < rectangle.end.y):
		return
	if not RrsSkillwayRules.overlaps(rectangle, pole.rectangle):
		return
	var sheet = RrsAssets.SAM_SKILLWAY_NEXT_POLE_RIGHT
	if left != moving.figure.faces_left:
		sheet = RrsAssets.SAM_SKILLWAY_NEXT_POLE_LEFT
	moving.figure.start(sheet)

func _grab_bar(left: bool) -> bool:
	var moving = movement
	var bar = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_POLE_BAR)
	var body = moving.sam()
	var right_edge = 0
	if not left and bar.end.x > body.end.x:
		moving.figure.turn(false)
		right_edge = bar.end.x + BAR_GRAB_RIGHT
	elif left and bar.position.x < body.position.x:
		moving.figure.turn(true)
		right_edge = bar.position.x + BAR_GRAB_LEFT
	else:
		return false
	moving.mode = RrsSkillwayMovement.Mode.BARS
	moving.kind = RrsSkillwayMovement.Kind.NONE
	moving.hand = 0
	var place = Vector2i(right_edge - RrsSkillwayFigure.STAND_SIZE.x, bar.position.y - BAR_ABOVE)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_HANG_START, place)
	return true

func _place_beside_hatch() -> void:
	var moving = movement
	var number = RrsAssets.SKILLWAY_REGION_HATCH_ROPE
	if not moving.regions.has(number):
		number = RrsAssets.SKILLWAY_REGION_HATCH_POLE
	if not moving.regions.has(number):
		return
	var hatch = moving.rectangle_of(number)
	var width = RrsSkillwayFigure.STAND_SIZE.x
	var left = moving.figure.faces_left
	var stand_x = 0
	if left:
		stand_x = hatch.position.x + HATCH_INSET - width
		if stand_x < 1:
			stand_x = hatch.end.x + HATCH_INSET - width
	else:
		stand_x = hatch.end.x - HATCH_INSET
		if stand_x + width > MAX_RIGHT_EDGE:
			stand_x = hatch.position.x + HATCH_INSET - width
	moving.figure.stand_at(Vector2i(stand_x, moving.figure.corner.y), left)
