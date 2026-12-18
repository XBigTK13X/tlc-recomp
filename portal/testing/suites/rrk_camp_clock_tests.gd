extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Arrival = RrkEntranceRules.Arrival
const State = RrkCampClockScreen.State

const SAVE_DIRECTORY = "user://test_rrk_camp_clock/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 125
const FRAME_LIMIT = 900

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrkCampClockScreen:
		return module.flow.base_screen() as RrkCampClockScreen

	func press_spot(spot_name: String) -> void:
		var rect = screen().hotspots.spot_rect(spot_name)
		click(Vector2(rect.get_center()))

	func press_spot_on(current: TlcScreen, spot_name: String) -> void:
		click(Vector2(current.hotspots.spot_rect(spot_name).get_center()))

	func press_set(set_number: int) -> void:
		press_spot(RrkCampClockScreen.PICTURE_SPOTS[screen().shown_sets.find(set_number)])

	func finish_line() -> void:
		var current = screen()
		if current == null or current.talker == null:
			return
		for handle in [current.talker.handle, current.intro_handle]:
			if handle != TlcSoundPool.NO_HANDLE:
				host.sound_pool.stop(handle)

	func frame() -> void:
		screen().advance_animation(FRAME_MILLISECONDS)

	func play_until(condition: Callable, finishes: bool = true) -> bool:
		for ii in FRAME_LIMIT:
			if condition.call():
				return true
			frame()
			if finishes and not condition.call():
				finish_line()
		return condition.call()

	func await_answer() -> bool:
		return play_until(func(): return screen().state == State.WAITING and not screen().talker.active)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_entry(runner)
	_test_first_visit(runner)
	_test_later_visit(runner)
	_test_rounds(runner)
	_test_story(runner)
	_test_exits(runner)

func _open(runner: Node, intro_played: bool = true, arrival: Arrival = Arrival.GATEWAY, reader_present: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if intro_played:
		session.mark_scene_e_intro_played(1)
	harness.module.open_learn(1, arrival, reader_present)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _table(harness: Harness) -> Dictionary:
	return harness.module.words().table(RrkAssets.TABLE_CAMP_CLOCK)

func _wrong_set(screen: RrkCampClockScreen) -> int:
	return screen.shown_sets.filter(func(number): return number != screen.rules.answer_set())[0]

func _test_entry(runner: Node) -> void:
	var harness = _open(runner)
	harness.module.show_entrance(1, Arrival.GATEWAY, Arrival.GATEWAY, true)
	harness.step(CHANGE_TICKS)
	var entrance = harness.module.flow.base_screen() as RrkEntranceScreen
	for ii in FRAME_LIMIT:
		if not entrance.locked:
			break
		entrance.advance_animation(FRAME_MILLISECONDS)
		for handle in harness.host.sound_pool.playing_handles():
			harness.host.sound_pool.stop(handle)
		harness.step()
	harness.press_spot_on(entrance, RrkEntranceProps.CLOCK_SPOT)
	harness.step(CHANGE_TICKS)
	var screen = harness.screen()
	var ok = screen != null and harness.module.stage.background_key == RrkAssets.P1_CLOCK_BACKGROUND
	ok = ok and screen.dial.sequence_name == "Hour7" and screen.pictures.is_empty()
	ok = ok and harness.host.music_player.current_key() != RrkAssets.P1_ENTRANCE_MUSIC_SOUND and not screen.allows_pop
	runner.assert_true(ok, "T1 the entrance clock opens the board without pictures, music, or POP")
	_close(harness)

func _test_first_visit(runner: Node) -> void:
	var harness = _open(runner, false)
	var screen = harness.screen()
	var ok = screen.locked and screen.played_clips == [RrkAssets.P1_CLOCK_INTRO_SOUND] and not screen.talker.active
	harness.press(KEY_ESCAPE)
	ok = ok and not screen.leaving and harness.module.session.scene_e_intro_played(1)
	harness.finish_line()
	runner.assert_true(ok and screen.pictures.size() == 3 and screen.state == State.ASKING, "T2 the first visit plays the locked instructions, then deals")
	screen.handle_back()
	_close(harness)

func _test_later_visit(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var ok = not screen.locked and screen.talker.active and screen.speaker.sequence_name == "StartTalk"
	harness.press_spot(RrkCampClockScreen.CLOCK_SPOT)
	harness.press_spot(RrkCampClockScreen.SPEAKER_SPOT)
	ok = ok and screen.played_clips.is_empty() and screen.pictures.is_empty()
	harness.play_until(func(): return screen.speaker.sequence_name == "Talk", false)
	ok = ok and screen.played_clips == [RrkAssets.P1_CLOCK_INTRO_AGAIN_SOUND]
	runner.assert_true(ok, "T3 a later visit says the short line unlocked and ignores the clock")
	runner.assert_true(harness.play_until(func(): return screen.pictures.size() == 3), "T3 a round follows the short line")
	_close(harness)

func _test_rounds(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.play_until(func(): return screen.pictures.size() == 3)
	var row: Array = _table(harness).stories[screen.rules.row_index].map(func(number): return int(number))
	var triple_start = row.find(screen.rules.answer_set())
	var triple = row.slice(triple_start, triple_start + 3)
	triple.sort()
	var sets = Array(screen.shown_sets.duplicate())
	sets.sort()
	var placed = range(3).all(func(ii): return screen.pictures[ii].cel_origin == RrkCampClockScreen.PICTURE_POSITIONS[ii])
	runner.assert_true(screen.dial.sequence_name == "Spin" and placed and sets == triple, "T4 a round spins the clock and places one triple")
	var questions: Array = RrkAssets.clock_hour_questions(screen.rules.hour())
	screen.played_clips.clear()
	harness.press_set(_wrong_set(screen))
	var locked_first = screen.locked and screen.played_clips.is_empty()
	harness.play_until(func(): return not screen.locked)
	harness.play_until(func(): return screen.speaker.sequence_name == "Talk", false)
	runner.assert_true(locked_first and screen.played_clips == questions and screen.state == State.ASKING, "T4 T5 the two hour clips run in order, locked through the first")
	var expected_dial = "Hour" + str(RrkCampClockRules.dial_hour(screen.rules.hour()))
	runner.assert_true(screen.dial.sequence_name == expected_dial, "T4 the clock stops on the dial hour")
	var wrong = _wrong_set(screen)
	var answer = screen.rules.answer_set()
	harness.press_set(wrong)
	var ok = screen.state == State.WRONG and screen.pictures_enabled and screen.rules.answer_set() == answer
	harness.play_until(func(): return screen.speaker.sequence_name == "Talk", false)
	ok = ok and screen.played_clips[-1] == _table(harness).wrong_clips[wrong - 1]
	var first_handle = screen.talker.handle
	harness.press_set(wrong)
	ok = ok and not screen.pool.is_active(first_handle) and screen.state == State.WRONG
	runner.assert_true(ok, "T5 T6 a wrong picture can cut the question and itself without changing the round")
	harness.await_answer()
	screen.played_clips.clear()
	harness.press_spot(RrkCampClockScreen.CLOCK_SPOT)
	ok = screen.state == State.ASKING and screen.locked
	harness.await_answer()
	harness.press_spot(RrkCampClockScreen.SPEAKER_SPOT)
	ok = ok and screen.state == State.ASKING
	harness.await_answer()
	runner.assert_true(ok and screen.played_clips == questions + questions, "T10 the clock and the loudspeaker replay the question when idle")
	var right_index = screen.shown_sets.find(answer)
	var picture = screen.pictures[right_index]
	screen.played_clips.clear()
	harness.press_set(answer)
	ok = picture.playing and picture.sequence_name == "Go" and not screen.pictures_enabled and not screen.locked
	harness.press_spot(RrkCampClockScreen.CLOCK_SPOT)
	harness.press_set(wrong)
	harness.play_until(func(): return screen.speaker.sequence_name == "Talk", false)
	ok = ok and screen.played_clips == [_table(harness).right_clips[answer - 1]]
	harness.play_until(func(): return screen.state == State.ASKING)
	runner.assert_true(ok and screen.pictures.size() == 3 and screen.pictures_enabled, "T7 the right picture animates, then the next round is dealt")
	_close(harness)

func _test_story(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.play_until(func(): return screen.pictures.size() == 3)
	var row_index = screen.rules.row_index
	var answers: Array = []
	for round_index in 3:
		harness.await_answer()
		answers.append(screen.rules.answer_set())
		if round_index == 2:
			screen.played_clips.clear()
		harness.press_set(screen.rules.answer_set())
		harness.play_until(func(): return screen.state != State.RIGHT)
	answers.sort()
	var table = _table(harness)
	var ok = screen.state == State.RECAP and screen.locked and Array(screen.shown_sets) == answers
	harness.press(KEY_ESCAPE)
	harness.press_spot(RrkCampClockScreen.BACK_SPOT)
	screen.handle_back()
	ok = ok and not screen.leaving
	runner.assert_true(ok, "T8 the third right answer starts a locked recap in hour order")
	var dials: Array = []
	for picture_index in 3:
		harness.play_until(func(): return screen.recap_index == picture_index)
		var picture = screen.pictures[picture_index]
		var started = picture.playing and screen.talker.handle == TlcSoundPool.NO_HANDLE
		harness.play_until(func(): return screen.talker.active and screen.speaker.sequence_name == "Talk", false)
		var hour = RrkCampClockRules.dial_hour(screen.rules.hour_of(answers[picture_index]))
		dials.append(started and screen.dial.sequence_name == "Hour" + str(hour))
	var expected: Array = [table.right_clips[screen.rules.answer_set() - 1], RrkAssets.P1_CLOCK_RECAP_START_SOUND]
	for set_number in answers:
		expected.append(RrkAssets.clock_recap_sound(set_number))
	runner.assert_true(dials == [true, true, true] and screen.played_clips == expected, "T8 each picture animates at its hour before its story clip")
	screen.played_clips.clear()
	harness.play_until(func(): return screen.state == State.CHEER and screen.speaker.sequence_name == "Talk")
	ok = not screen.locked and screen.played_clips.size() == 1 and RrkAssets.P1_CLOCK_CHEER_SOUNDS.has(screen.played_clips[0])
	harness.press_spot(RrkCampClockScreen.CLOCK_SPOT)
	ok = ok and screen.played_clips.size() == 1
	harness.play_until(func(): return screen.state == State.ASKING)
	runner.assert_true(ok and screen.rules.row_index != row_index, "T9 a cheer leads to a new story")
	_close(harness)

func _test_exits(runner: Node) -> void:
	for way in ["sprite", "escape", "android"]:
		var reader_present = way != "escape"
		var harness = _open(runner, true, Arrival.SKILL_SITE, reader_present)
		var screen = harness.screen()
		if way == "sprite":
			harness.press_spot(RrkCampClockScreen.BACK_SPOT)
		elif way == "escape":
			harness.press(KEY_ESCAPE)
		else:
			harness.module.handle_back()
		var ok = screen.leaving
		harness.step(CHANGE_TICKS)
		var entrance = harness.module.flow.base_screen() as RrkEntranceScreen
		ok = ok and entrance != null and entrance.arrival == Arrival.SKILL_SITE and entrance.reader_present == reader_present
		ok = ok and harness.host.sound_pool.playing_handles().is_empty()
		var stored = RrkSession.load_from(SAVE_DIRECTORY)
		stored.set_active_profile(PLAYER_NAME)
		runner.assert_true(ok and stored.scene_e_intro_played(1), "T11 T12 " + way + " returns to the entrance and saves the intro flag")
		_close(harness)
