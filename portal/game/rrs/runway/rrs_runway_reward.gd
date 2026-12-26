class_name RrsRunwayReward
extends RefCounted

static func finish(session: RrsSession, course: RrsRunwayCourse) -> void:
	session.store_result(course.earned, course.possible(), course.earned, RrsRunwayRules.bonus(course.earned, course.possible()))
	session.advance()
