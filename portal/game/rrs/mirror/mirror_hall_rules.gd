class_name RrsMirrorHallRules
extends RefCounted

enum Opening { INTRODUCTION, SILENT, PRAISE }

static func opening(finished: bool, has_round: bool) -> Opening:
	if has_round:
		return Opening.SILENT
	return Opening.PRAISE if finished else Opening.INTRODUCTION

static func visitor_waits(finished: bool, has_round: bool) -> bool:
	return finished or has_round

static func board_is_open(finished: bool, has_round: bool) -> bool:
	return not finished or has_round

static func door_is_open(finished: bool) -> bool:
	return finished

static func dismisses_visitor(finished: bool, has_round: bool) -> bool:
	return finished and not has_round

static func enter_leaves(finished: bool) -> bool:
	return finished

static func next_different(previous: int, drawn: int, count: int) -> int:
	return (drawn + 1) % count if drawn == previous else drawn
