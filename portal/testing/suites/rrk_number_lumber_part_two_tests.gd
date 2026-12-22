extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const PartOne = preload("res://testing/suites/rrk_number_lumber_tests.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_number_lumber.gd")

const PATH = 3

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PartOne.PACK_PATH):
		print("SKIP: no retail pack at " + PartOne.PACK_PATH)
		return
	_test_entry(runner)
	_test_rewards(runner)
	_test_reward_lines(runner)
	_test_bonus(runner)
	_test_owl(runner)
	_test_level_sign(runner)
	_test_pop(runner)

func _open(runner: Node, counter: int = 0, practice_level: int = 0, visited: bool = true, bonus: bool = false) -> PartOne.Harness:
	ShellTestSupport.clear_directory(PartOne.SAVE_DIRECTORY)
	var harness = PartOne.Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PartOne.PACK_PATH), PartOne.SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PartOne.PLAYER_NAME)
	session.set_active_profile(PartOne.PLAYER_NAME)
	session.set_counter(PATH, counter)
	if visited:
		session.mark_visited(RrkNumberLumberScreen.VISIT_INDEX)
	if bonus:
		session.award_bonus(PATH)
	if practice_level > 0:
		session.practice = true
		session.set_practice_level(PATH, practice_level)
	harness.module.show_screen("skill_site", PATH)
	harness.step(PartOne.CHANGE_TICKS)
	return harness

func _close(harness: PartOne.Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(PartOne.SAVE_DIRECTORY)

func _cross(harness: PartOne.Harness) -> void:
	harness.settle()
	Routes.cross(harness.screen())

func _cross_for_reward(harness: PartOne.Harness) -> void:
	harness.settle()
	var screen = harness.screen()
	screen.rules.reward_step(screen.session().counter(PATH), screen.session().practice)
	Routes.cross(screen)

func _heard(harness: PartOne.Harness, start: int) -> Array:
	var wanted = RrkAssets.NUMBER_LUMBER_REWARD_SOUNDS + RrkAssets.NUMBER_LUMBER_MATTIE_REWARD_SOUNDS
	return harness.clips_after(start).filter(func(clip): return wanted.has(clip))

func _test_entry(runner: Node) -> void:
	var babs = RrkAssets.NUMBER_LUMBER_BABS_FIRST_SOUNDS
	var mattie = RrkAssets.NUMBER_LUMBER_MATTIE_FIRST_SOUNDS
	var wade = RrkAssets.NUMBER_LUMBER_BABS_WADE_SOUND
	var level_lines = RrkAssets.NUMBER_LUMBER_MATTIE_LEVEL_SOUNDS
	var harness = _open(runner, 0, 0, false)
	runner.assert_true(harness.module.session.visited(RrkNumberLumberScreen.VISIT_INDEX), "E1 the visit is recorded on entry")
	harness.settle()
	runner.assert_eq(harness.clips_after(0), [babs[0], mattie[0], babs[1], mattie[1], wade, level_lines[0]], "E1 first visit lines")
	runner.assert_true(not harness.screen().talking_babs.player.visible and harness.screen().babs.jumper.visible, "E1 the jumping Babs takes over")
	_close(harness)
	for case in [[3, [wade, level_lines[1]]], [4, [wade]], [12, [wade]]]:
		harness = _open(runner, case[0])
		harness.settle()
		runner.assert_eq(harness.clips_after(0), case[1], "E1 later visit lines at counter %d" % case[0])
		_close(harness)

func _test_rewards(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	_cross(harness)
	runner.assert_true(harness.play_until(func(): return screen.reward.gopher != null), "E2 the gopher comes after the crossing")
	runner.assert_eq(screen.reward.gopher.sequence_name, "NoReward", "E2 the first crossing gives nothing")
	var first = screen.board
	harness.play_until(func(): return screen.board != first)
	_cross(harness)
	harness.play_until(func(): return screen.reward.gopher != null)
	runner.assert_eq(screen.reward.gopher.sequence_name, "Reward", "E2 the second crossing rewards")
	runner.assert_eq(screen.session().counter(PATH), 0, "E2 nothing is saved before the gopher shows the supply")
	runner.assert_true(harness.play_until(func(): return screen.reward.gopher.current_cel == RrkAssets.NUMBER_LUMBER_GOPHER_ITEM_CEL), "E2 the gopher shows the supply")
	runner.assert_eq(screen.session().counter(PATH), 1, "E2 the supply is saved at that cel")
	runner.assert_eq(screen.reward.items.cel_origin, RrkAssets.NUMBER_LUMBER_ITEM_POSITIONS[0], "E3 the first supply picture position")
	runner.assert_true(screen.reward.items.visible and screen.locked, "E3 the picture shows while input stays locked")
	_close(harness)

func _test_reward_lines(runner: Node) -> void:
	var babs_numbers = [0, 1, 2, 4, 5, 3, 6, 7, 8, 9, 10, 11]
	var mattie_numbers = [0, 1, 2, 6, 5, 4, 7, 8, 9, 10, 11, 12]
	var exits = ["Exit1", "Exit2", "ExitLevel"]
	for counter in range(1, 13):
		var harness = _open(runner, counter - 1, 0, true, true)
		var screen = harness.screen()
		_cross_for_reward(harness)
		var start = screen.played_clips.size()
		var first = screen.board
		var expected = [RrkAssets.NUMBER_LUMBER_REWARD_SOUNDS[babs_numbers[counter - 1]], RrkAssets.NUMBER_LUMBER_MATTIE_REWARD_SOUNDS[mattie_numbers[counter - 1]]]
		if counter == 3:
			expected.append(RrkAssets.NUMBER_LUMBER_LEVEL_EXIT_SOUND)
		runner.assert_true(harness.play_until(func(): return screen.reward.gopher != null and screen.reward.gopher.sequence_name.begins_with("Exit")), "E2 the gopher leaves at counter %d" % counter)
		runner.assert_eq(screen.reward.gopher.sequence_name, exits[(counter - 1) % 3], "E2 gopher exit at counter %d" % counter)
		runner.assert_true(harness.play_until(func(): return screen.board != first or screen.reward.offering), "E2 the reward ends at counter %d" % counter)
		runner.assert_eq(_heard(harness, start), expected, "E2 lines at counter %d" % counter)
		runner.assert_eq(screen.reward.offering, counter % 3 == 0, "E5 owl offer at counter %d" % counter)
		if screen.reward.offering:
			runner.assert_true(not screen.reward.items.visible, "E3 the picture hides at counter %d" % counter)
			screen.reward.decline()
			runner.assert_true(screen.locked, "E5 declining locks")
			harness.play_until(func(): return screen.board != first)
			runner.assert_eq(screen.board.level, mini(counter / 3 + 1, 4), "E3 level of the next board at counter %d" % counter)
		else:
			runner.assert_eq(screen.reward.items.cel_origin, RrkAssets.NUMBER_LUMBER_ITEM_POSITIONS[counter - 1], "E3 picture position at counter %d" % counter)
		_close(harness)
	var full = _open(runner, 12, 0, true, true)
	_cross_for_reward(full)
	full.play_until(func(): return full.screen().reward.gopher != null)
	runner.assert_eq(full.screen().reward.gopher.sequence_name, "NoReward", "E2 counter 12 never rewards")
	_close(full)

func _test_bonus(runner: Node) -> void:
	var harness = _open(runner, 6)
	var screen = harness.screen()
	_cross_for_reward(harness)
	var first = screen.board
	harness.play_until(func(): return screen.reward.gopher != null and screen.reward.gopher.current_cel == RrkAssets.NUMBER_LUMBER_GOPHER_ITEM_CEL)
	runner.assert_eq(screen.reward.items.cel_origin, RrkAssets.NUMBER_LUMBER_ITEM_POSITIONS[RrkAssets.NUMBER_LUMBER_BONUS_FRAME], "E4 the bonus picture")
	runner.assert_true(screen.session().bonus(PATH) > 0 and screen.session().counter(PATH) == 6, "E4 the flag is saved and the counter stays")
	runner.assert_true(harness.play_until(func(): return screen.reward.cut.active), "E4 the cutscene starts")
	runner.assert_eq(screen.stage.background_key, RrkAssets.NUMBER_LUMBER_CUT_BACKGROUND, "E4 cutscene backdrop")
	runner.assert_true(screen.reward.cut.mouth.playing and not screen.river.level_sign.is_visible_in_tree(), "E4 the board hides behind the mouth")
	runner.assert_true(harness.play_until(func(): return screen.reward.cut.spike != null), "E4 Spike follows the mouth")
	runner.assert_eq(screen.reward.cut.spike.sequence_name, "Found1", "E4 Spike's line by bonus items owned")
	runner.assert_true(harness.play_until(func(): return not screen.reward.cut.active), "E4 the cutscene ends")
	runner.assert_true(screen.stage.background_key == RrkAssets.NUMBER_LUMBER_BACKGROUND and screen.river.level_sign.is_visible_in_tree(), "E4 the board screen returns")
	runner.assert_true(screen.talking_babs.player.sequence_name == "Pause" and screen.reward.gopher.sequence_name == "ExitLevel", "E4 Babs pauses and the gopher leaves")
	runner.assert_true(harness.play_until(func(): return screen.board != first), "E4 the next board follows")
	runner.assert_true(screen.reward.special.visible and not screen.reward.items.visible, "E4 the owned bonus shows on the next board")
	_close(harness)

func _test_owl(runner: Node) -> void:
	var harness = _open(runner, 2)
	var screen = harness.screen()
	_cross_for_reward(harness)
	runner.assert_true(harness.play_until(func(): return screen.reward.offering), "E5 the owl offers a ride")
	runner.assert_true(not screen.locked and screen.reward.owl.sequence_name == "Talk", "E5 input unlocks after the owl talks")
	var first = screen.board
	for ii in 400:
		screen.advance_animation(Routes.FRAME_MILLISECONDS)
		screen.on_tick()
	runner.assert_true(screen.reward.offering and screen.board == first, "E5 the offer does not time out")
	screen.on_hotspot(RrkNumberLumberReward.OWL_SPOT)
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_eq(harness.module.current_route.name, "owl_ride", "E5 accepting starts the owl ride")
	_close(harness)
	harness = _open(runner, 2)
	screen = harness.screen()
	_cross_for_reward(harness)
	harness.play_until(func(): return screen.reward.offering)
	first = screen.board
	harness.click(Vector2(60, 40))
	runner.assert_eq(screen.reward.owl.sequence_name, "FlyAway", "E5 a click elsewhere declines")
	runner.assert_true(harness.play_until(func(): return screen.board != first), "E5 a new board is dealt")
	_close(harness)
	harness = _open(runner, 2)
	screen = harness.screen()
	_cross_for_reward(harness)
	harness.play_until(func(): return screen.reward.offering)
	harness.click(Vector2(RrkAssets.NUMBER_LUMBER_BACK_REGION.get_center()))
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_eq(harness.module.current_route.name, "entrance", "E5 back works during the offer")
	_close(harness)
	harness = _open(runner, 11, 0, true, true)
	screen = harness.screen()
	for other in range(1, RrkAssets.PATH_COUNT + 1):
		if other != PATH:
			screen.session().set_counter(other, RrkProgress.SUPPLY_MAX)
			screen.session().award_bonus(other)
	_cross_for_reward(harness)
	harness.play_until(func(): return screen.leaving)
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_eq(harness.module.current_route.name, "closing", "E5 completion goes to the closing")
	_close(harness)

func _test_level_sign(runner: Node) -> void:
	var picker = PartOne.new()
	var harness = _open(runner)
	harness.settle()
	harness.click(picker._opaque_point(harness.screen().river.level_sign))
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkSuppliesListScreen, "E6 the level sign opens the supplies list")
	_close(harness)
	harness = _open(runner, 0, 1)
	var screen = harness.screen()
	harness.settle()
	harness.click(picker._opaque_point(screen.river.level_sign))
	harness.step(PartOne.CHANGE_TICKS)
	var dialog = harness.module.flow.top_screen() as RrkLevelSetScreen
	runner.assert_true(dialog != null and dialog.choose(3), "E6 practice opens the level dialog")
	harness.module.go_back()
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_true(screen.board.level == 3 and screen.river.level_sign.current_cel == 2, "E6 the board is rebuilt at the new level")
	for crossing in 2:
		var first = screen.board
		harness.settle()
		screen.babs.position = RrkNumberLumberRules.LONG_FINISH - 1
		screen.choose(1)
		harness.play_until(func(): return screen.reward.gopher != null)
		runner.assert_eq(screen.reward.gopher.sequence_name, "NoReward", "E6 practice never rewards")
		harness.play_until(func(): return screen.board != first)
	_close(harness)

func _test_pop(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.settle()
	screen.choose(3)
	harness.play_until(func(): return screen.babs.position > 0)
	_assert_pop_keeps(runner, harness, screen.babs.jumper, "mid-jump")
	harness.settle()
	runner.assert_true(screen.babs.counted == 3 and not screen.locked, "E7 the jumps finish after POP")
	_close(harness)
	harness = _open(runner, 6)
	screen = harness.screen()
	_cross_for_reward(harness)
	harness.play_until(func(): return screen.reward.cut.active)
	_assert_pop_keeps(runner, harness, screen.reward.cut.mouth, "mid-cutscene")
	runner.assert_true(harness.play_until(func(): return not screen.reward.cut.active), "E7 the cutscene finishes after POP")
	_close(harness)

func _assert_pop_keeps(runner: Node, harness: PartOne.Harness, player: RrkAnimationPlayer, moment: String) -> void:
	var screen = harness.screen()
	var board = screen.board
	var position = screen.babs.position
	screen.open_pop()
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_true(harness.module.flow.top_screen() is RrkPopScreen, "E7 POP opens " + moment)
	var index = player.placement_index
	screen.advance_animation(Routes.FRAME_MILLISECONDS * 8)
	runner.assert_eq(player.placement_index, index, "E7 animation waits under POP " + moment)
	harness.module.go_back()
	harness.step(PartOne.CHANGE_TICKS)
	runner.assert_true(screen.board == board and screen.babs.position == position, "E7 the board and position stay " + moment)
