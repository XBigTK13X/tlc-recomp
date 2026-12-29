class_name TlcTouchStick
extends RefCounted

signal moved(center: Vector2, knob: Vector2)

const NO_FINGER = -2
const MOUSE_FINGER = -1
const DEAD_ZONE = 10.0
const AXIS_SHARE = 0.5

var area = Rect2i()
var rest_center = Vector2.ZERO
var radius = 0.0
var center = Vector2.ZERO
var offset = Vector2.ZERO
var _directions: Dictionary = {}
var _finger = NO_FINGER

static func create(touch_area: Rect2i, resting_place: Vector2, reach: float, directions: Dictionary) -> TlcTouchStick:
	var stick = TlcTouchStick.new()
	stick.area = touch_area
	stick.rest_center = resting_place
	stick.center = resting_place
	stick.radius = reach
	stick._directions = directions
	return stick

func press(finger: int, point: Vector2) -> void:
	if _finger != NO_FINGER or not Rect2(area).has_point(point):
		return
	_finger = finger
	center = point if point.distance_to(rest_center) > radius else rest_center
	_aim(point)

func drag(finger: int, point: Vector2) -> void:
	if finger == _finger:
		_aim(point)

func release(finger: int) -> void:
	if finger == _finger:
		reset()

func reset() -> void:
	_finger = NO_FINGER
	center = rest_center
	offset = Vector2.ZERO
	moved.emit(center, center)

func holds(control_name: String) -> bool:
	if not _directions.has(control_name) or offset.length() < DEAD_ZONE:
		return false
	return offset.normalized().dot(Vector2(_directions[control_name])) > AXIS_SHARE

func _aim(point: Vector2) -> void:
	offset = (point - center).limit_length(radius)
	moved.emit(center, center + offset)
