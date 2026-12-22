class_name RrkActionReactionRules
extends RefCounted

enum Story { PIE, BUBBLES }
enum After { CLICK, AUTO, ENDINGS, NEXT }

const STORY_COUNT = 2
const ENDING_COUNT = 3

var _stories: Array = []
var _story: Story = Story.PIE
var _chain = 0
var _page = 0

static func create(stories: Array) -> RrkActionReactionRules:
	var rules = RrkActionReactionRules.new()
	rules._stories = stories
	return rules

func story() -> Story:
	return _story

func cel() -> int:
	return int(_record()[0])

func sound() -> String:
	return _record()[1]

func after() -> After:
	return int(_record()[2]) as After

func turn_page() -> bool:
	if after() != After.CLICK and after() != After.AUTO:
		return false
	_page += 1
	return true

func choose_ending(index: int) -> bool:
	if after() != After.ENDINGS or index < 0 or index >= ENDING_COUNT:
		return false
	_chain = index + 1
	_page = 0
	return true

func replay_story() -> bool:
	if after() != After.NEXT:
		return false
	_chain = 0
	_page = 0
	while cel() != -1:
		_page += 1
	return true

func other_story() -> bool:
	if after() != After.NEXT:
		return false
	_story = Story.BUBBLES if _story == Story.PIE else Story.PIE
	_chain = 0
	_page = 0
	return true

func _record() -> Array:
	return _stories[_story][_chain][_page]
