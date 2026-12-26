class_name RrsSkillwayFalls
extends RefCounted

const OVER_OFFSET = 50
const HATCH_INSET = 30
const PROP_OFFSET_LEFT = 148
const PROP_OFFSET_RIGHT = 88
const PROP_OFFSET_UP = 141
const WATER_PROP_BEHIND = 60
const WATER_PROP_DROP = 83
const WATER_SAM_AHEAD = 83
const FLOOR_ABOVE_LANDING = 147
const TUBE_INSET = 12
const MAX_LEVEL = 2

var movement: RrsSkillwayMovement

func _init(owner: RrsSkillwayMovement) -> void:
	movement = owner

func pit_test() -> bool:
	var moving = movement
	if moving.level > MAX_LEVEL:
		return false
	var sheet = moving.figure.sheet
	var allowed = sheet == 0 or sheet == RrsAssets.SAM_SKILLWAY_CROUCH or sheet == RrsAssets.SAM_SKILLWAY_WALK or sheet == RrsAssets.SAM_SKILLWAY_LEAP
	if not allowed or not moving.regions.has(RrsAssets.SKILLWAY_REGION_PIT):
		return false
	var body = moving.sam()
	var left = moving.figure.faces_left
	var pit = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_PIT)
	var over = false
	if left:
		var probe = body.position.x + OVER_OFFSET
		over = pit.position.x < probe and probe < pit.end.x and pit.position.x < body.position.x
	else:
		var probe = body.end.x - OVER_OFFSET
		over = pit.position.x < probe and probe < pit.end.x and body.end.x < pit.end.x
	if not over:
		return false
	var back_clear = body.end.x > pit.end.x if left else body.position.x < pit.position.x
	if moving.held_up and not moving.touching(RrsAssets.SKILLWAY_REGION_NO_LEAP) and back_clear:
		_leap(pit, left)
		return true
	fall(false)
	return true

func leap_over_pit() -> bool:
	var moving = movement
	if not moving.regions.has(RrsAssets.SKILLWAY_REGION_PIT):
		return false
	if moving.touching(RrsAssets.SKILLWAY_REGION_NO_LEAP):
		return false
	var pit = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_PIT)
	var body = moving.sam()
	var left = moving.figure.faces_left
	if not (pit.position.y < body.end.y and body.end.y < pit.end.y):
		return false
	var near = false
	if left:
		near = body.position.x <= pit.end.x and pit.end.x < body.end.x
	else:
		near = body.position.x < pit.position.x and pit.position.x <= body.end.x
	if not near:
		return false
	if moving.touching(RrsAssets.SKILLWAY_REGION_OBSTACLE):
		if RrsSkillwayRules.overlaps(moving.rectangle_of(RrsAssets.SKILLWAY_REGION_OBSTACLE), pit):
			return false
	moving.walking = false
	moving.figure.front_to(pit.end.x if left else pit.position.x)
	if moving.touching(RrsAssets.SKILLWAY_REGION_SLIDE_HOOK):
		moving.mode = RrsSkillwayMovement.Mode.RIDE
		moving.ride_sheet = RrsAssets.SAM_SKILLWAY_SLIDE
		moving.play(RrsAssets.SKILLWAY_SLIDE_SOUND)
		moving.figure.start(RrsAssets.SAM_SKILLWAY_SLIDE, Vector2i(364, 136))
		return true
	moving.mode = RrsSkillwayMovement.Mode.PIT_LEAP
	moving.figure.start(RrsAssets.SAM_SKILLWAY_LEAP_PIT)
	return true

func fall(immediate: bool) -> void:
	var moving = movement
	moving.is_locked = true
	moving.walking = false
	moving.pending = "fall"
	if immediate:
		return
	var left = moving.figure.faces_left
	var pit = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_PIT)
	var hatch_number = 0
	if moving.regions.has(RrsAssets.SKILLWAY_REGION_HATCH_ROPE):
		hatch_number = RrsAssets.SKILLWAY_REGION_HATCH_ROPE
	elif moving.regions.has(RrsAssets.SKILLWAY_REGION_HATCH_POLE):
		hatch_number = RrsAssets.SKILLWAY_REGION_HATCH_POLE
	if hatch_number != 0:
		var hatch = moving.rectangle_of(hatch_number)
		if RrsSkillwayRules.overlaps(pit, hatch):
			moving.figure.front_to(hatch.position.x + HATCH_INSET if left else hatch.end.x - HATCH_INSET)
			moving.figure.start(RrsAssets.SAM_SKILLWAY_FALL_HATCH)
			return
	moving.figure.front_to(pit.position.x if left else pit.end.x)
	var prop = moving.props.first_of(RrsAssets.SKILLWAY_PROP_PIT)
	if prop.is_empty():
		return
	var origin: Vector2i = prop.corner
	var place_x = origin.x + (PROP_OFFSET_LEFT if left else PROP_OFFSET_RIGHT)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_FALL_PROP, Vector2i(place_x, origin.y - PROP_OFFSET_UP))

func begin_tube() -> void:
	movement.is_locked = true
	movement.walking = false
	movement.pending = "tube"

func continue_pending() -> void:
	var what = movement.pending
	movement.pending = ""
	if what == "fall":
		_land_below()
	elif what == "tube":
		_leave_tube()

func _leap(pit: Rect2i, left: bool) -> void:
	var moving = movement
	moving.walking = false
	moving.figure.front_to(pit.end.x if left else pit.position.x)
	moving.mode = RrsSkillwayMovement.Mode.PIT_LEAP
	moving.figure.start(RrsAssets.SAM_SKILLWAY_LEAP_PIT)

func _land_below() -> void:
	var moving = movement
	var left_edge = moving.sam().position.x
	if not moving.change_picture(moving.picture - 4):
		moving.is_locked = false
		return
	moving.ground = RrsSkillwayMovement.START_GROUND
	moving.level = 0
	moving.mode = RrsSkillwayMovement.Mode.GROUND
	moving.is_locked = false
	moving.fell.emit()
	var splash = moving.props.find(RrsAssets.SKILLWAY_PROP_SPLASH, moving.sam())
	if not splash.is_empty():
		splash.corner = Vector2i(left_edge - WATER_PROP_BEHIND, moving.ground + WATER_PROP_DROP)
		moving.figure.turn(false)
		moving.figure.start(RrsAssets.SAM_SKILLWAY_FALL_WATER, Vector2i(left_edge + WATER_SAM_AHEAD, RrsSkillwayMovement.START_GROUND))
		return
	var height = RrsSkillwayMovement.START_GROUND
	if moving.regions.has(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER):
		moving.ground = moving.rectangle_of(RrsAssets.SKILLWAY_REGION_FLOOR_LOWER).position.y - FLOOR_ABOVE_LANDING
		height = moving.ground
	moving.play(RrsAssets.SKILLWAY_FALL_LAND_SOUND)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_FALL_FLOOR, Vector2i(left_edge, height))

func _leave_tube() -> void:
	var moving = movement
	var up = moving.regions.has(RrsAssets.SKILLWAY_REGION_TUBE_UP)
	var target = moving.picture + 4 if up else moving.picture - 4
	if not moving.change_picture(target):
		moving.is_locked = false
		return
	moving.level = 0
	moving.tubes_armed = false
	var tube = moving.props.first_of(RrsAssets.SKILLWAY_PROP_TUBE)
	var edge = moving.figure.corner.x
	if not tube.is_empty():
		edge = tube.corner.x + TUBE_INSET
	var left = moving.figure.faces_left
	var stand_x = edge if left else edge - RrsSkillwayFigure.STAND_SIZE.x
	moving.figure.stand_at(Vector2i(stand_x, moving.ground), left)
	moving.turn_to(not left)
	moving.is_locked = false
	moving.play(RrsAssets.SKILLWAY_TUBE_OUT_SOUND)
	moving.figure.start(RrsAssets.SAM_SKILLWAY_TUBE_OUT)
