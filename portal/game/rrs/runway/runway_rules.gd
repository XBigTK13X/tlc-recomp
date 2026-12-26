class_name RrsRunwayRules
extends RefCounted

const RUNS_PER_PART = 4
const SCREEN_WIDTH = 640
const PERFECT_BONUS = 100

static func part_of(run: int) -> int:
	return floori(float(run) / RUNS_PER_PART)

static func step_milliseconds(run_row: Dictionary) -> int:
	return floori(1000.0 / int(run_row.steps_per_second))

static func next_draw(count: int, last: int, random: RandomNumberGenerator) -> int:
	var drawn = random.randi_range(0, count - 1)
	if drawn == last:
		return (drawn + 1) % count
	return drawn

static func bonus(earned: int, possible: int) -> int:
	return PERFECT_BONUS if earned == possible else 0

static func mirrored_x(left: int, width: int) -> int:
	return SCREEN_WIDTH - left - width
