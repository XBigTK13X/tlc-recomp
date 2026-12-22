class_name RrkClosingRules
extends RefCounted

enum Phase { OPENING, FAR_FIRE, CAMPFIRE_INTRO, FREE, STORY, SPIKE, CERTIFICATE, CREDITS, DONE }

const CREDIT_PAGES = 12
const CREDIT_PAGE_MS = 5000
const STORY_COUNT = 9
const MATTIE = "mattie"
const FIRST_STORY = {"babs": 1, "reader": 2, "pierre": 3, "baby_bear": 4}
const SECOND_STORY_OFFSET = 4
const MATTIE_STORY = 9
const KID_REPLY_COUNT = 4

var phase = Phase.OPENING
var story = 0
var _second_click = {}
var _credit_page = 0

static func opening_clip(story_version: int) -> int:
	return story_version % 2

static func story_for(character: String, second_click: bool) -> int:
	if character == MATTIE:
		return MATTIE_STORY
	if not FIRST_STORY.has(character):
		return 0
	return FIRST_STORY[character] + (SECOND_STORY_OFFSET if second_click else 0)

func character_clicked(character: String) -> int:
	if phase != Phase.FREE:
		return 0
	var chosen = 0
	if character == MATTIE:
		chosen = MATTIE_STORY
	elif FIRST_STORY.has(character):
		var second = bool(_second_click.get(character, false))
		chosen = story_for(character, second)
		_second_click[character] = not second
	if chosen == 0:
		return 0
	story = chosen
	phase = Phase.STORY
	return chosen

func story_ended() -> void:
	if phase == Phase.STORY:
		phase = Phase.FREE
		story = 0

func kid_reply(roll: int) -> int:
	return RrkAssets.CLOSING_KID_REPLY_INDEXES[posmod(roll, KID_REPLY_COUNT)]

func stop_pressed() -> bool:
	if phase != Phase.FREE:
		return false
	phase = Phase.SPIKE
	return true

func begin_credits() -> void:
	phase = Phase.CREDITS
	_credit_page = 0

func advance_credits() -> bool:
	_credit_page += 1
	if _credit_page >= CREDIT_PAGES:
		phase = Phase.DONE
		return false
	return true

func credit_page() -> int:
	return mini(_credit_page, CREDIT_PAGES - 1)
