class_name RrkEntranceRules
extends RefCounted

enum Arrival { SKILL_SITE, GATEWAY, LEARN }
enum Exit { CAMPSITE, SKILL_SITE }

const IDLE_DRAWS = 10

static func restored_arrival(arrival: Arrival, saved_arrival: Arrival) -> Arrival:
	return saved_arrival if arrival == Arrival.LEARN else arrival

static func mattie_click_clip(arrival: Arrival, supply_count: int) -> String:
	if arrival == Arrival.SKILL_SITE:
		return RrkAssets.P1_ENTRANCE_MAT_CLICK_SITE_SOUND
	if supply_count >= RrkProgress.SUPPLY_MAX:
		return RrkAssets.P1_ENTRANCE_MAT_CLICK_FULL_SOUND
	return RrkAssets.P1_ENTRANCE_MAT_CLICK_SOUND

static func exit_sequences(arrival: Arrival, exit: Exit, host_present: bool) -> Array[String]:
	if exit == Exit.CAMPSITE:
		return ["LeaveLong"] if arrival == Arrival.SKILL_SITE else ["Leave"]
	if arrival == Arrival.SKILL_SITE:
		return ["GoPath1D"]
	if host_present:
		return ["Movie8", "Movie8B"]
	return ["Movie8B"]

static func draw_idle(previous: int, rng: RandomNumberGenerator, draws: int = IDLE_DRAWS) -> int:
	var value = previous
	while value == previous:
		value = rng.randi_range(0, draws - 1)
	return value
