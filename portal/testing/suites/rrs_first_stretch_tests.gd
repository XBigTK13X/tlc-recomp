extends RefCounted

const Support = preload("res://testing/suites/rrs_overlay_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const SAVE_DIRECTORY = "user://test_rrs_first_stretch/"
const STEP_MILLISECONDS = 84
const STEP_LIMIT = 1500
const SKILLWAY_STEP_LIMIT = 60
const SKILLWAY_KEYS = {
	0: [[KEY_RIGHT, 3], [KEY_LEFT, 3], [KEY_UP, 60], [KEY_LEFT, 60], [KEY_RIGHT, 60], [KEY_RIGHT, 60], [KEY_RIGHT, 60], [KEY_LEFT, 60], [KEY_UP, 60], [KEY_RIGHT, 32], [KEY_RIGHT, 32], [KEY_RIGHT, 16], [KEY_UP, 60]],
	1: [[KEY_LEFT, 60], [KEY_LEFT, 60], [KEY_RIGHT, 32], [KEY_UP, 32], [KEY_LEFT, 60], [KEY_UP, 8]],
}
const SCIENCE_VISITOR_POINT = Vector2i(263, 261)
const FIRST_DOOR = 1001
const SECOND_DOOR = 1002
const FIRST_WAY = ["world", "skillway_entrance", "skillway", "progress", "mirror_hall", "mirror", "mirror_hall", "progress", "activity_room"]
const SECOND_WAY = ["world", "runway_entrance", "runway", "progress", "skillway_entrance", "skillway", "progress", "activity_room", "science", "activity_room", "progress", "skillway_entrance"]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(Support.PACK_PATH):
		print("SKIP: no retail pack at " + Support.PACK_PATH)
		return
	for way in [["amy", FIRST_DOOR, FIRST_WAY], ["ben", SECOND_DOOR, SECOND_WAY]]:
		var harness = Support.open(runner, SAVE_DIRECTORY)
		var visited = _play(harness, way[0], way[1], way[2].size())
		runner.assert_eq(visited, way[2], "from sign in through door %d with clicks and keys only" % way[1])
		Support.close(harness)

func _play(harness: Support.Harness, player_name: String, door: int, stop_count: int) -> Array:
	harness.key(KEY_SPACE)
	for letter in player_name:
		var event = EngineTestSupport.key_press(letter.to_upper().unicode_at(0) as Key)
		event.unicode = letter.unicode_at(0)
		harness.module.flow.handle_input(event)
	harness.key(KEY_ENTER)
	var visited: Array = []
	var shown_id = harness.base().get_instance_id()
	while visited.size() < stop_count:
		if not _wait_for_next(harness, shown_id):
			return visited + ["stuck after " + harness.module.current_route.name]
		var shown = harness.base()
		shown_id = shown.get_instance_id()
		if shown is RrsTransitionScreen:
			harness.click_at(SCIENCE_VISITOR_POINT)
			continue
		visited.append(harness.module.current_route.name)
		if visited.size() < stop_count:
			_play_screen(harness, shown, door)
	return visited

func _wait_for_next(harness: Support.Harness, shown_id: int) -> bool:
	for ii in STEP_LIMIT:
		if harness.base().get_instance_id() != shown_id:
			return true
		harness.finish_voices()
		harness.advance(STEP_MILLISECONDS)
		harness.step()
	return false

func _play_screen(harness: Support.Harness, screen: RrsScreen, door: int) -> void:
	harness.advance(STEP_MILLISECONDS, 2)
	if screen is RrsWorldScreen:
		_run_until(harness, func(): return screen.state not in [RrsWorldScreen.State.ARRIVING, RrsWorldScreen.State.FIRST_VISIT])
		if screen.view_composition.find_row(door) < 0:
			_hold(harness, KEY_RIGHT, true)
			_run_until(harness, func(): return screen.view_composition.find_row(door) >= 0)
			_hold(harness, KEY_RIGHT, false)
			_run_until(harness, func(): return screen.sam.is_ready())
		harness.click_at(screen.view_composition.region(door).get_center())
	elif screen is RrsSkillwayScreen:
		_walk_out(harness, screen)
	elif screen is RrsMirrorScreen or screen is RrsScienceScreen:
		_answer(harness, screen)
	elif screen is RrsActivityRoomScreen and not screen.finished:
		harness.click_at(SCIENCE_VISITOR_POINT)
	elif not screen is RrsRunwayScreen:
		harness.key(KEY_ENTER)

func _walk_out(harness: Support.Harness, screen: RrsSkillwayScreen) -> void:
	for action in SKILLWAY_KEYS[screen.place]:
		_hold(harness, action[0], true)
		for ii in action[1]:
			if not screen.has_left:
				harness.advance(STEP_MILLISECONDS)
		_hold(harness, action[0], false)
		for ii in SKILLWAY_STEP_LIMIT:
			if screen.has_left:
				return
			harness.advance(STEP_MILLISECONDS)
			if screen.movement.figure.is_standing():
				break

func _hold(harness: Support.Harness, keycode: Key, is_held: bool) -> void:
	var event = EngineTestSupport.key_press(keycode)
	event.pressed = is_held
	harness.module.flow.handle_input(event)

func _answer(harness: Support.Harness, screen: RrsScreen) -> void:
	var screen_id = screen.get_instance_id()
	harness.key(KEY_SHIFT)
	for ii in STEP_LIMIT:
		if harness.base().get_instance_id() != screen_id:
			return
		if screen.board.buttons_on:
			harness.key(KEY_LEFT if RrsMirrorRules.is_left(screen.round_state.section(), int(screen.level_row.right_count)) else KEY_RIGHT)
		harness.advance(STEP_MILLISECONDS)
		harness.finish_voices()
		harness.step()

func _run_until(harness: Support.Harness, condition: Callable) -> void:
	for ii in STEP_LIMIT:
		if condition.call():
			return
		harness.finish_voices()
		harness.advance(STEP_MILLISECONDS)
