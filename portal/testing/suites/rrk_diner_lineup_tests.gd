extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Routes = preload("res://testing/suites/rrk_exit_route_diner_lineup.gd")
const Target = RrkDinerLineupDrop.Target
const Kind = RrkDinerLineupRules.Kind

const SAVE_DIRECTORY = "user://test_rrk_diner_lineup/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 600
const DEAL_LIMIT = 80
const EMPTY = RrkDinerLineupBoard.EMPTY

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkDinerLineupScreen:
		return module.flow.base_screen() as RrkDinerLineupScreen

	func pool() -> TlcSoundPool:
		return host.sound_pool

	func button(point: Vector2, pressed: bool, device: int = 0) -> void:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.device = device
		module.flow.handle_input(event)

	func motion(point: Vector2) -> void:
		var event = InputEventMouseMotion.new()
		event.position = point
		module.flow.handle_input(event)

	func item_point(item: int) -> Vector2:
		var player: RrkAnimationPlayer = screen().board.items[item]
		var size = screen().board.item_size(item)
		var center = Vector2(player.cel_origin) + Vector2(size) / 2.0
		var best = center
		var best_distance = INF
		for yy in size.y:
			for xx in size.x:
				var point = Vector2(player.cel_origin + Vector2i(xx, yy))
				var distance = point.distance_squared_to(center)
				if distance < best_distance and player.current_cel_pixel(point):
					best = point
					best_distance = distance
		return best

	func drop_point(item: int, point: Vector2, target: int, slot: int) -> Vector2:
		var board = screen().board
		return point - Vector2(board.items[item].placed_position()) + Vector2(board.slot_position(item, target, slot))

	func carry(item: int, target: int, slot: int) -> void:
		var point = item_point(item)
		button(point, true)
		button(point, false)
		var goal = drop_point(item, point, target, slot)
		motion(goal)
		button(goal, true)
		button(goal, false)

	func play_until(condition: Callable) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			screen().advance_animation(FRAME_MILLISECONDS)
			if not condition.call():
				var current = screen()
				for handle in [current.pierre.handle, current.mattie.handle, current.delivery_handle, current.reward.owl_handle]:
					if handle != TlcSoundPool.NO_HANDLE:
						pool().stop(handle)
		return condition.call()

	func play_to_line(talker: RrkDinerLineupTalker) -> void:
		for ii in FRAME_LIMIT:
			if talker.handle != TlcSoundPool.NO_HANDLE or not talker.active:
				return
			screen().advance_animation(FRAME_MILLISECONDS)

	func clips_after(start: int) -> Array:
		return screen().played_clips.slice(start)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_slots(runner)
	_test_moving(runner)
	_test_praise(runner)
	_test_wrong(runner)
	_test_characters(runner)
	_test_exits(runner)
	_test_exit_routes(runner)

func _open(runner: Node, practice_level: int = 0, prepare: Callable = Callable(), skip_entry: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if practice_level > 0:
		session.practice = true
		session.set_practice_level(2, practice_level)
	if prepare.is_valid():
		prepare.call(session)
	harness.module.show_screen("skill_site", 2)
	harness.step(CHANGE_TICKS)
	if skip_entry:
		harness.screen().finish_speaking()
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _deal_until(harness: Harness, condition: Callable) -> bool:
	for ii in DEAL_LIMIT:
		if condition.call(harness.screen().board.dealt):
			return true
		harness.screen().deal_round()
	return false

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and screen.stage.background_key == RrkAssets.DINER_LINEUP_BACKGROUND, "B1 the path 2 skill site is Diner Lineup on its backdrop")
	runner.assert_true(screen.mattie.player.placed_position() == Vector2i(37, 273) and screen.pierre.player.visible, "B1 Mattie rests and Pierre has appeared for the entry lines")
	runner.assert_true(screen.level_list.current_cel == 0 and screen.level_list.placed_position() == Vector2i(121, 6), "B1 the list shows level 1")
	runner.assert_true(not screen.supplies.visible and not screen.banjo.visible, "B1 no supply or banjo yet")
	runner.assert_true(screen.board.placemats.filter(func(mat): return mat.visible).size() == 3, "B1 three placemats at level 1")
	var signs = screen.board.signs
	runner.assert_true(signs[0].current_cel == screen.board.dealt.left_sign and signs[1].current_cel == screen.board.dealt.right_sign and signs[1].placed_position() == Vector2i(531, 143), "B1 both signs show the round's words")
	runner.assert_true(harness.host.music_player.current_key() == RrkAssets.DINER_LINEUP_MUSIC and harness.host.music_player.is_looping(), "B1 music loops when on")
	_close(harness)
	harness = _open(runner, 0, func(session):
		session.set_counter(2, RrkProgress.BONUS_TRIGGER_COUNT)
		session.award_bonus(2)
		session.set_counter(2, 7)
		session.set_music_enabled(false))
	screen = harness.screen()
	var item: Dictionary = screen.supplies.sequences["DefSeq"].placements[6]
	runner.assert_true(screen.supplies.visible and screen.supplies.current_cel == int(item.frame) and screen.banjo.visible, "B1 the supply picture and owned banjo show")
	runner.assert_true(screen.level_list.current_cel == 2 and screen.board.placemats.filter(func(mat): return mat.visible).size() == 4, "B1 level 3 has four placemats")
	runner.assert_true(harness.host.music_player.current_key() != RrkAssets.DINER_LINEUP_MUSIC, "B1 no music when off")
	_close(harness)
	harness = _open(runner, 1, func(session): session.set_counter(2, 4))
	runner.assert_true(not harness.screen().supplies.visible and not harness.screen().banjo.visible, "B1 practice shows no supplies")
	_close(harness)

func _test_slots(runner: Node) -> void:
	for level in range(1, 5):
		var harness = _open(runner, level)
		var screen = harness.screen()
		var slot_x: Array = screen.board.table["levels"][level - 1]["slot_x"]
		var kinds = RrkDinerLineupRules.LATE_KINDS if level >= 3 else RrkDinerLineupRules.EARLY_KINDS
		for kind in kinds:
			var found = _deal_until(harness, func(dealt): return dealt.kind == kind)
			var board = screen.board
			var rested = found and board.items.size() == slot_x.size()
			for ii in board.items.size():
				var size = board.item_size(ii)
				rested = rested and board.items[ii].visible and board.items[ii].current_cel == board.dealt.counter_order[ii]
				rested = rested and board.items[ii].placed_position() == Vector2i(int(slot_x[ii]) - size.x / 2, 266 - size.y)
			runner.assert_true(rested and not board.shelf.any(func(item): return item != EMPTY), "B2 level %d kind %d items sit on the counter" % [level, kind])
		_close(harness)

func _test_moving(runner: Node) -> void:
	var harness = _open(runner, 1)
	var board = harness.screen().board
	var start: Vector2i = board.items[0].placed_position()
	var point = harness.item_point(0)
	harness.button(point, true)
	harness.button(point, false)
	runner.assert_true(board.held == 0 and board.counter[0] == EMPTY, "B3 a click picks the item up and frees its place")
	harness.motion(point + Vector2(40, -30))
	runner.assert_true(board.items[0].placed_position() == start + Vector2i(40, -30), "B3 the held item follows the pointer")
	var goal = point - Vector2(start) + Vector2(board.slot_position(0, Target.SHELF, 1))
	harness.button(goal, true)
	runner.assert_true(board.held == EMPTY and board.shelf[1] == 0 and board.items[0].placed_position() == board.slot_position(0, Target.SHELF, 1), "B3 the next click places it on the shelf")
	var other = harness.item_point(1)
	harness.button(other, true)
	harness.button(harness.drop_point(1, other, Target.SHELF, 1), true)
	runner.assert_true(board.shelf[1] == 0 and board.counter[1] == 1 and board.items[1].placed_position() == board.slot_position(1, Target.COUNTER, 1), "B3 a full slot sends the item back")
	harness.button(other, true)
	harness.button(Vector2(20, 100), true)
	runner.assert_true(board.held == EMPTY and board.counter[1] == 1 and harness.screen() != null and not harness.screen().leaving, "B3 an out of range drop returns and does nothing else")
	harness.carry(0, Target.COUNTER, 0)
	runner.assert_true(board.counter[0] == 0 and board.shelf[1] == EMPTY, "B3 an item moves back off the shelf")
	harness.button(other, true, InputEvent.DEVICE_ID_EMULATION)
	var dragged = harness.drop_point(1, other, Target.SHELF, 0)
	harness.motion(dragged)
	harness.button(dragged, false, InputEvent.DEVICE_ID_EMULATION)
	runner.assert_true(board.held == EMPTY and board.shelf[0] == 1, "a finger drag drops on lifting")
	_close(harness)

func _test_praise(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	var dealt = screen.board.dealt
	var start = screen.played_clips.size()
	for slot in dealt.answer.size():
		harness.carry(Routes.item_on_counter(screen, dealt.answer[slot]), Target.SHELF, slot)
	harness.play_to_line(screen.pierre)
	runner.assert_true(screen.locked and harness.clips_after(start) == [RrkAssets.DINER_LINEUP_PRAISE_SOUNDS[dealt.voice]], "B4 a right shelf locks and plays the praise line")
	harness.press(KEY_ESCAPE)
	runner.assert_true(not screen.leaving, "B7 Escape is ignored while locked")
	screen.handle_back()
	runner.assert_true(not screen.leaving, "B7 back is ignored while locked")
	runner.assert_true(harness.play_until(func(): return screen.board.dealt != dealt and not screen.locked), "a new round follows the praise")
	_close(harness)

func _test_wrong(runner: Node) -> void:
	var harness = _open(runner, 2)
	var screen = harness.screen()
	_deal_until(harness, func(dealt): return dealt.kind != Kind.HEIGHT)
	var dealt = screen.board.dealt
	var swapped = dealt.answer.duplicate()
	swapped[2] = dealt.answer[3]
	swapped[3] = dealt.answer[2]
	var start = screen.played_clips.size()
	Routes.fill_shelf(screen, swapped)
	var kept = screen.board.shelf.map(func(item): return item != EMPTY)
	runner.assert_true(screen.locked and kept == [true, true, false, false] and screen.board.counter[0] != EMPTY and screen.board.counter[1] != EMPTY and screen.board.counter[2] == EMPTY, "B4 only the wrong items return, filling the counter from the left")
	harness.play_until(func(): return not screen.locked)
	var right_hint = screen.line_clip("hint", "right")
	runner.assert_true(harness.clips_after(start).filter(func(clip): return not clip.is_empty()) == [RrkAssets.DINER_LINEUP_PIERRE_HINT_SOUND, right_hint], "B5 a wrong right end gets the right hint")
	start = screen.played_clips.size()
	Routes.fill_shelf(screen, swapped)
	harness.play_to_line(screen.mattie)
	runner.assert_true(harness.clips_after(start) == [RrkAssets.DINER_LINEUP_MATTIE_HINT_SOUNDS[screen.rules.hint_number(dealt)]] and screen.mattie.active, "B5 the second wrong plays Mattie's hint")
	harness.play_until(func(): return not screen.locked)
	for order in [[1, 0, 2, 3], [0, 2, 1, 3], [3, 2, 1, 0]]:
		screen.deal_round()
		dealt = screen.board.dealt
		start = screen.played_clips.size()
		Routes.fill_shelf(screen, order.map(func(index): return dealt.answer[index]))
		var expected = [RrkAssets.DINER_LINEUP_PIERRE_HINT_SOUND, screen.line_clip("hint", "left"), screen.line_clip("hint", "right")]
		if order == [1, 0, 2, 3]:
			expected = [RrkAssets.DINER_LINEUP_PIERRE_HINT_SOUND, screen.line_clip("hint", "left")]
		elif order == [0, 2, 1, 3]:
			expected = [RrkAssets.DINER_LINEUP_PIERRE_WRONG_SOUND]
		harness.play_until(func(): return not screen.locked)
		runner.assert_true(harness.clips_after(start) == expected and expected.all(func(clip): return clip != ""), "B5 wrong order %s plays its lines" % [order])
	_close(harness)

func _test_characters(runner: Node) -> void:
	var harness = _open(runner, 1)
	var screen = harness.screen()
	var start = screen.played_clips.size()
	screen.on_hotspot(RrkDinerLineupScreen.MATTIE_SPOT)
	screen.on_hotspot(RrkDinerLineupScreen.MATTIE_SPOT)
	harness.play_to_line(screen.mattie)
	runner.assert_true(harness.clips_after(start) == [RrkAssets.DINER_LINEUP_MATTIE_CLICK_SOUND], "B6 Mattie talks once when clicked twice")
	var asked = false
	var greeted = false
	for ii in DEAL_LIMIT:
		start = screen.played_clips.size()
		screen.on_hotspot(RrkDinerLineupScreen.PIERRE_SPOT)
		harness.play_to_line(screen.pierre)
		asked = asked or screen.played_clips[start] == RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND
		greeted = greeted or screen.played_clips[start] == RrkAssets.DINER_LINEUP_PIERRE_CLICK_SOUND
		harness.play_until(func(): return not screen.pierre.active)
		if asked and greeted:
			break
	runner.assert_true(asked and greeted and not screen.mattie.active and screen.pierre.player.visible, "B6 Pierre stops Mattie and draws between both lines")
	start = screen.played_clips.size()
	screen.on_hotspot(RrkDinerLineupScreen.GIGGLE_SPOT)
	screen.on_hotspot(RrkDinerLineupScreen.GIGGLE_SPOT)
	runner.assert_true(harness.clips_after(start) == [RrkAssets.DINER_LINEUP_GIGGLE_SOUND], "B6 the giggle does not restart")
	screen.idle(0)
	runner.assert_true(screen.mattie.active, "B6 idle draw 0 is Mattie's line")
	screen.idle(1)
	runner.assert_true(screen.pierre.active and not screen.mattie.active, "B6 idle draw 1 is Pierre's line")
	screen.pierre.stop()
	screen.idle(2)
	screen.idle(3)
	runner.assert_true(screen.pierre.player.sequence_name == "PIdle" and screen.mattie.player.sequence_name == "MIdle", "B6 idle draws 2 and 3 fidget")
	_close(harness)

func _test_exits(runner: Node) -> void:
	var harness = _open(runner)
	harness.press(KEY_ESCAPE)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "entrance" and harness.module.current_route.path == 2, "B7 Escape leaves for the entrance")
	_close(harness)
	harness = _open(runner, 1)
	harness.button(Vector2(20, 100), true)
	harness.step(CHANGE_TICKS)
	runner.assert_true(harness.module.current_route.name == "practice", "B7 the back region returns to practice")
	_close(harness)
	harness = _open(runner)
	var board = harness.screen().board
	var point = harness.item_point(0)
	harness.button(point, true)
	harness.motion(point + Vector2(0, -60))
	harness.press(KEY_ESCAPE)
	runner.assert_true(board.held == EMPTY and board.counter[0] == 0 and not harness.screen().leaving, "B7 Escape while holding only puts the item back")
	_close(harness)

func _test_exit_routes(runner: Node) -> void:
	for route in Routes.ROUTES:
		var harness = _open(runner)
		var routes = preload("res://testing/suites/rrk_exit_routes.gd").new()
		var portal_host = Node.new()
		portal_host.set_script(preload("res://testing/suites/rrk_exit_route_host.gd"))
		portal_host.module = harness.module
		portal_host.game_host = harness.host
		runner.assert_true(routes.leave(portal_host, route), "exit route " + route + " leaves the game")
		portal_host.free()
		_close(harness)
