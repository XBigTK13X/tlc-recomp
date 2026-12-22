class_name RrkSeasonsScrapbookRules
extends RefCounted

enum Season { SUMMER, AUTUMN, WINTER, SPRING }

const SEASON_COUNT = 4
const CANVAS = Vector2i(496, 310)
const MONTHS_PER_SEASON = 3
const CELS_PER_SOUND_GAP = 10

var season: Season = Season.SUMMER
var month_click = 0

func select_season(next: Season) -> bool:
	if next == season:
		return false
	season = next
	month_click = 0
	return true

func cels(of_season: Season) -> Array[int]:
	var first: int = RrkAssets.SCRAPBOOK_FIRST_CELS[of_season]
	var result: Array[int] = []
	for ii in RrkAssets.SCRAPBOOK_CEL_COUNTS[of_season]:
		result.append(first + ii)
	return result

func tray_position(of_season: Season, slot: int) -> Vector2i:
	return RrkAssets.SCRAPBOOK_TRAY_POSITIONS[of_season][slot]

func next_month_clip() -> int:
	month_click = month_click % MONTHS_PER_SEASON + 1
	return RrkAssets.SCRAPBOOK_MONTH_BASES[season] + month_click

static func drop_sound_number(cel: int) -> int:
	@warning_ignore("integer_division")
	return cel + 1 + cel / CELS_PER_SOUND_GAP

static func is_discarded(position: Vector2i) -> bool:
	return position.x > CANVAS.x or position.y > CANVAS.y

static func placed_position(position: Vector2i, size: Vector2i) -> Vector2i:
	return Vector2i(mini(position.x, CANVAS.x - size.x), mini(position.y, CANVAS.y - size.y))
