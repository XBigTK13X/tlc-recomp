class_name RrkDanceHallRules
extends RefCounted

const NO_BUTTON = -1

static func button_count() -> int:
	return RrkAssets.DANCE_HALL_SONGS.size()

static func song_for(button: int) -> Dictionary:
	if button < 0 or button >= button_count():
		return {}
	return RrkAssets.DANCE_HALL_SONGS[button]

static func button_at(point: Vector2) -> int:
	for button in button_count():
		if RrkAssets.DANCE_HALL_BUTTON_RECTS[button].has_point(Vector2i(point)):
			return button
	return NO_BUTTON

static func button_cel(button: int) -> int:
	return button * 3
