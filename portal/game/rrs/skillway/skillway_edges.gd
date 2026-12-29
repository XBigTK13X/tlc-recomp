class_name RrsSkillwayEdges
extends RefCounted

const EDGE_MARGIN = 20
const MIDDLE = 320
const SCREEN_WIDTH = 640

var movement: RrsSkillwayMovement

func _init(owner: RrsSkillwayMovement) -> void:
	movement = owner

func limit() -> int:
	if movement.figure.faces_left:
		return movement.regions.limit_left
	return movement.regions.limit_right

func limit_inside(body: Rect2i) -> bool:
	var edge = limit()
	if movement.figure.faces_left:
		return body.position.x <= edge and edge < body.end.x
	return body.position.x < edge and edge <= body.end.x

func walk(left: bool) -> void:
	if movement.figure.faces_left != left:
		movement.turn_to(left)
	movement.walking = true
	edge_test()
	if movement.walking and not limit_inside(movement.sam()):
		movement.figure.start(RrsAssets.SAM_SKILLWAY_WALK)
		if left:
			movement.walked_left.emit()
		else:
			movement.walked_right.emit()
	else:
		movement.walking = false

func edge_test() -> void:
	var moving = movement
	if moving.mode == RrsSkillwayMovement.Mode.CLIMB:
		return
	var body = moving.sam()
	var left = moving.figure.faces_left
	var off_left = left and body.end.x < EDGE_MARGIN
	var off_right = not left and body.position.x > SCREEN_WIDTH - EDGE_MARGIN
	if moving.inside and (off_left or off_right):
		_leave_screen(body, left)
		return
	if moving.mode == RrsSkillwayMovement.Mode.BARS or moving.mode == RrsSkillwayMovement.Mode.RIDE:
		return
	var sheet = moving.figure.sheet
	var running = sheet == RrsAssets.SAM_SKILLWAY_WALK or sheet == RrsAssets.SAM_SKILLWAY_LEAP_PIT or sheet == RrsAssets.SAM_SKILLWAY_LEAP
	if running and limit_inside(body):
		moving.figure.front_to(limit())
		moving.walking = false
		_after_wall()
		return
	if not moving.walking:
		return
	if _obstacle(body, left, sheet):
		return
	if _side_way_out(body, left):
		return
	if _bump(body, left):
		return
	_step_down(body, left)

func finish_way_out() -> void:
	var moving = movement
	var number = moving.way_out
	moving.way_out = 0
	if number == RrsAssets.SKILLWAY_REGION_DOOR_SIDE_EXIT or number == RrsAssets.SKILLWAY_REGION_DOOR_UP:
		moving.finish_room()
		return
	var below = number == RrsAssets.SKILLWAY_REGION_DOOR_SIDE_DOWN or number == RrsAssets.SKILLWAY_REGION_STAIRS_DOWN
	var target = moving.picture - 4 if below else moving.picture + 4
	if not moving.change_picture(target):
		return
	moving.pause_steps = RrsSkillwayMovement.PAUSE_SIDE
	moving.turn_to(not moving.figure.faces_left)

func _after_wall() -> void:
	var moving = movement
	if moving.touching(RrsAssets.SKILLWAY_REGION_PIT):
		moving.falls.fall(true)
		return
	if not moving.tubes_armed:
		return
	var has_up = moving.regions.has(RrsAssets.SKILLWAY_REGION_TUBE_UP)
	if moving.touching(RrsAssets.SKILLWAY_REGION_TUBE_UP) or (not has_up and moving.touching(RrsAssets.SKILLWAY_REGION_TUBE_DOWN)):
		moving.falls.begin_tube()

func _leave_screen(body: Rect2i, left: bool) -> void:
	var moving = movement
	var open_side = moving.regions.find(RrsAssets.SKILLWAY_REGION_OPEN_SIDE, body, left)
	if not open_side.is_empty():
		var rectangle: Rect2i = open_side.rectangle
		if (left and rectangle.position.x < MIDDLE) or (not left and rectangle.end.x > MIDDLE):
			moving.finish_room()
			return
	var target = moving.picture - 1 if left else moving.picture + 1
	if moving.pictures.has(target):
		moving.due_picture = target
		return
	moving.figure.front_to(_outer_edge(left))
	moving.walking = false

func _outer_edge(left: bool) -> int:
	var edge = limit()
	if edge > 0 and edge < SCREEN_WIDTH:
		return edge
	return 1 if left else SCREEN_WIDTH - 1

func _near_edge(rectangle: Rect2i, left: bool) -> int:
	return rectangle.end.x if left else rectangle.position.x

func _obstacle(body: Rect2i, left: bool, sheet: int) -> bool:
	var moving = movement
	var found = moving.regions.find(RrsAssets.SKILLWAY_REGION_OBSTACLE, body, left)
	if found.is_empty():
		return false
	var rectangle: Rect2i = found.rectangle
	if not (rectangle.position.y < body.end.y and body.end.y < rectangle.end.y):
		return false
	var hit = false
	if left:
		hit = rectangle.position.x < body.position.x and body.position.x <= rectangle.end.x
	else:
		hit = rectangle.position.x <= body.end.x and body.end.x < rectangle.end.x
	if not hit:
		return false
	if moving.level == 2 and sheet != RrsAssets.SAM_SKILLWAY_WALK:
		return true
	moving.figure.front_to(_near_edge(rectangle, left))
	moving.walking = false
	var box = moving.regions.find(RrsAssets.SKILLWAY_REGION_BOX_SECOND, body, left)
	if moving.level == 2 and not box.is_empty() and box.rectangle.position.y == rectangle.position.y:
		moving.figure.start(RrsAssets.SAM_SKILLWAY_LEAP)
	return true

func _side_way_out(body: Rect2i, left: bool) -> bool:
	var moving = movement
	var order = [
		RrsAssets.SKILLWAY_REGION_DOOR_SIDE_EXIT,
		RrsAssets.SKILLWAY_REGION_DOOR_SIDE_DOWN,
		RrsAssets.SKILLWAY_REGION_DOOR_SIDE_UP,
		RrsAssets.SKILLWAY_REGION_STAIRS_UP,
		RrsAssets.SKILLWAY_REGION_STAIRS_DOWN,
	]
	for number in order:
		if not moving.regions.has(number):
			continue
		var rectangle = moving.rectangle_of(number)
		var hit = false
		if left:
			hit = rectangle.position.x < body.position.x and body.position.x <= rectangle.end.x
		else:
			hit = rectangle.position.x <= body.end.x and body.end.x < rectangle.end.x
		if not hit:
			return false
		moving.figure.front_to(_near_edge(rectangle, left))
		moving.walking = false
		moving.way_out = number
		var sheet = RrsAssets.SAM_SKILLWAY_SIDE_DOOR
		if number == RrsAssets.SKILLWAY_REGION_STAIRS_UP:
			sheet = RrsAssets.SAM_SKILLWAY_STAIRS_UP
		elif number == RrsAssets.SKILLWAY_REGION_STAIRS_DOWN:
			sheet = RrsAssets.SAM_SKILLWAY_STAIRS_DOWN
		else:
			moving.play(RrsAssets.SKILLWAY_SIDE_DOOR_SOUND)
		moving.figure.start(sheet)
		return true
	return false

func _bump(body: Rect2i, left: bool) -> bool:
	var moving = movement
	if moving.level > 1:
		return false
	var number = RrsAssets.SKILLWAY_REGION_BOX if moving.level == 0 else RrsAssets.SKILLWAY_REGION_BOX_SECOND
	var found = moving.regions.find(number, body, left)
	if found.is_empty():
		return false
	var rectangle: Rect2i = found.rectangle
	if not body.end.y < rectangle.end.y:
		return false
	var hit = false
	if left:
		hit = body.position.x <= rectangle.end.x and rectangle.end.x < body.end.x
	else:
		hit = body.position.x < rectangle.position.x and rectangle.position.x <= body.end.x
	if not hit:
		return false
	moving.figure.front_to(_near_edge(rectangle, left))
	moving.walking = false
	return true

func _step_down(body: Rect2i, left: bool) -> void:
	var moving = movement
	if moving.level == 0:
		return
	var number = RrsAssets.SKILLWAY_REGION_BOX if moving.level == 1 else RrsAssets.SKILLWAY_REGION_BOX_SECOND
	var found = moving.regions.find(number, body, left)
	var rectangle = Rect2i() if found.is_empty() else found.rectangle
	var past = body.position.x <= rectangle.position.x if left else body.end.x >= rectangle.end.x
	if not past:
		return
	moving.figure.stand_from_move()
	moving.walking = false
	moving.level -= 1
	moving.play(RrsAssets.SKILLWAY_STEP_SOUND)
	moving.figure.start(moving.step_down_sheet())
