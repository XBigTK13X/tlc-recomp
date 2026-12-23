extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrf_progress_clock/"
const PACK_PATH = "res://retail/rrf.tlczip"
const PLAYER_NAME = "Amy"
const SEED = 7
const HALF_ROUNDS = 24
const EXIT_POINT = Vector2(100, 455)
const EMPTY_POINT = Vector2(10, 10)
const VOICE_TICK_LIMIT = 600
const IDLE_TICKS = 600

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrfModule

	func _module() -> TlcShellModule:
		return module

	func screen() -> RrfProgressClockScreen:
		return module.flow.base_screen() as RrfProgressClockScreen

	func picture() -> RrfProgressPicture:
		return module.flow.top_screen() as RrfProgressPicture

	func table() -> Dictionary:
		return module.words().progress_clock()

	func count_to(total: int) -> void:
		for rule in module.session.clock_table.activities:
			for ii in int(rule.rounds):
				if module.session.total_rounds() >= total:
					return
				module.session.count_round(rule.activity)

	func visit(screen_name: String = "progress_clock") -> void:
		module.replace_screen(screen_name)
		step()

	func wait_for_voice_end() -> void:
		finish_voices([screen().music_handle])
		step_until(func(): return screen().state == RrfProgressClockScreen.State.WAITING, VOICE_TICK_LIMIT)

	func enter_clock(total: int) -> void:
		count_to(total)
		module.session.clear_first_visit("progress_clock")
		visit()
		wait_for_voice_end()

	func point_at(spot: String) -> Vector2:
		return Vector2(screen().hotspots.spot_rect(spot).get_center())

	func move(point: Vector2) -> void:
		var motion = InputEventMouseMotion.new()
		motion.position = point
		module.flow.handle_input(motion)

	func cursor_after_move(point: Vector2) -> String:
		move(point)
		return module.cursors.current_name

	func open_picture() -> RrfProgressPicture:
		click(point_at("picture"))
		step()
		return picture()

	func voice() -> String:
		return screen().voice_key

	func is_waiting() -> bool:
		return screen().state == RrfProgressClockScreen.State.WAITING

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	for test_name in [
		"_test_entry_voices", "_test_first_visit", "_test_marks", "_test_mark_clicks", "_test_speaker",
		"_test_cursors", "_test_leaving", "_test_options", "_test_picture", "_test_picture_closing", "_test_quiet",
	]:
		var harness = _open(runner)
		call(test_name, runner, harness)
		harness.stop()

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrf", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY, RrfAssets.NATIVE_SIZE)
	harness.module = RrfModule.new()
	harness.start_module()
	harness.module.random_pick.random.seed = SEED
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.module.session.clear_first_visit("hub")
	return harness

func _test_entry_voices(runner: Node, harness: Harness) -> void:
	harness.visit()
	var table = harness.table()
	runner.assert_true(harness.voice() == str(table.empty_voice) and harness.screen().music_handle != TlcSoundPool.NO_HANDLE, "nothing done: the empty voice over the song")
	harness.press(KEY_A)
	runner.assert_true(harness.is_waiting() and harness.module.session.is_first_visit("progress_clock"), "the empty voice can be cut and keeps the flag")
	for total in [23, HALF_ROUNDS, 48]:
		harness.visit("hub")
		harness.count_to(total)
		harness.module.session.clear_first_visit("progress_clock")
		harness.visit()
		var voices: Array = table.early_voices if total < HALF_ROUNDS else table.late_voices
		runner.assert_true(voices.has(harness.voice()), "total " + str(total) + " greets with its run")

func _test_first_visit(runner: Node, harness: Harness) -> void:
	harness.count_to(4)
	harness.visit()
	var first_voice = str(harness.table().first_visit_voice)
	runner.assert_true(harness.voice() == first_voice, "a first visit with progress has its own voice")
	harness.press(KEY_A)
	harness.click(harness.point_at("speaker"))
	harness.click(harness.point_at("picture"))
	runner.assert_true(not harness.is_waiting() and harness.voice() == first_voice and harness.picture() == null, "the first visit voice ignores keys and clicks")
	harness.press(KEY_ESCAPE)
	harness.step()
	runner.assert_true(harness.module.current_screen == "hub" and harness.module.session.is_first_visit("progress_clock"), "leaving during it keeps the flag")
	harness.visit()
	harness.wait_for_voice_end()
	runner.assert_true(harness.is_waiting() and not harness.module.session.is_first_visit("progress_clock"), "the flag is cleared when the voice is over")

func _test_marks(runner: Node, harness: Harness) -> void:
	harness.visit()
	runner.assert_true(harness.screen().marks.drawn.is_empty() and harness.module.stage.stamped_cels().is_empty(), "nothing done draws no mark")
	for rule in harness.module.session.clock_table.activities:
		for ii in 3:
			harness.module.session.count_round(rule.activity)
	harness.visit("hub")
	harness.visit()
	var expected: Array = []
	for row in harness.table().clock_marks:
		for frame in 3:
			expected.append([row.activity, frame])
	var shown = harness.screen().marks.drawn.map(func(mark): return [mark.activity, mark.frame])
	runner.assert_true(shown == expected, "frames 0 to count - 1 of each sheet, in table order")
	runner.assert_true(harness.module.stage.stamped_cels().size() == expected.size(), "the marks are stamped")

func _test_mark_clicks(runner: Node, harness: Harness) -> void:
	harness.enter_clock(48)
	var screen = harness.screen()
	var voices: Dictionary = {}
	for row in harness.table().clock_marks:
		voices[row.activity] = str(row.voice)
	var points: Dictionary = {}
	var overlap = Vector2i(-1, -1)
	var clear = Vector2i(-1, -1)
	for row_position in range(0, 400, 2):
		for column in range(0, 640, 2):
			var point = Vector2i(column, row_position)
			var spot = screen.hotspots.spot_at(Vector2(point))
			if spot == "":
				clear = point
			if spot != "marks":
				continue
			var hits = _activities_under(screen.marks, point)
			if hits.size() == 1:
				points[hits[0]] = point
			elif hits.size() > 1:
				overlap = point
	runner.assert_true(points.size() == voices.size(), "every mark has a pixel of its own")
	for activity in points:
		harness.click(Vector2(points[activity]))
		runner.assert_true(harness.voice() == voices[activity] and not harness.is_waiting(), activity + " mark plays its voice, cutting the one before")
	if overlap.x >= 0:
		harness.click(Vector2(overlap))
		runner.assert_true(harness.voice() == voices[_activities_under(screen.marks, overlap).back()], "the later painted mark wins")
	harness.wait_for_voice_end()
	var before = harness.voice()
	harness.click(Vector2(clear))
	runner.assert_true(harness.is_waiting() and harness.voice() == before, "a transparent pixel does nothing")
	harness.click(Vector2(points.values()[0]))
	harness.click(EMPTY_POINT)
	runner.assert_true(harness.is_waiting(), "the empty background cuts the voice")
	harness.module.session.delete_profile(PLAYER_NAME)
	harness.module.session.create_profile(PLAYER_NAME)
	harness.module.session.sign_in(PLAYER_NAME)
	harness.visit("hub")
	harness.visit()
	harness.wait_for_voice_end()
	harness.click(Vector2(points.values()[0]))
	runner.assert_true(harness.is_waiting(), "a mark with no rounds does nothing")

func _test_speaker(runner: Node, harness: Harness) -> void:
	harness.visit()
	harness.click(harness.point_at("speaker"))
	runner.assert_true(harness.table().early_voices.has(harness.voice()), "with nothing done the speaker uses early voices")
	harness.visit("hub")
	harness.enter_clock(HALF_ROUNDS - 1)
	harness.click(harness.point_at("speaker"))
	runner.assert_true(harness.table().early_voices.has(harness.voice()), "23 rounds is early")
	harness.module.session.count_round(harness.module.session.clock_table.activities.back().activity)
	var heard: Array = []
	for ii in 5:
		harness.click(harness.point_at("speaker"))
		if harness.table().late_voices.has(harness.voice()) and not heard.has(harness.voice()):
			heard.append(harness.voice())
	runner.assert_true(heard.size() == 5, "five late clicks give five different voices")

func _test_cursors(runner: Node, harness: Harness) -> void:
	harness.enter_clock(HALF_ROUNDS)
	var exit_cursor = str(RrfAssets.CLOCK_EXIT_CURSOR)
	var arrow = str(RrfAssets.CursorNumber.ARROW)
	var pointing = str(RrfAssets.CursorNumber.POINTING)
	var mark = harness.screen().marks.drawn[0]
	var mark_point = _opaque_point(harness.screen(), mark)
	for point in [harness.point_at("speaker"), harness.point_at("picture"), mark_point]:
		runner.assert_true(harness.cursor_after_move(point) == pointing, "waiting points at " + str(point))
	runner.assert_true(harness.cursor_after_move(EXIT_POINT) == exit_cursor and harness.cursor_after_move(EMPTY_POINT) == arrow, "exit strip and background cursors")
	harness.click(harness.point_at("speaker"))
	runner.assert_true(harness.cursor_after_move(harness.point_at("speaker")) == arrow and harness.cursor_after_move(mark_point) == arrow, "arrow while speaking")
	runner.assert_true(harness.cursor_after_move(EXIT_POINT) == exit_cursor, "the exit strip keeps its cursor while speaking")

func _test_leaving(runner: Node, harness: Harness) -> void:
	harness.count_to(4)
	var inputs = {
		"the strip": func(): harness.click(EXIT_POINT),
		"Escape": func(): harness.press(KEY_ESCAPE),
		"back": func(): harness.module.handle_back(),
	}
	for input_name in inputs:
		for reached in ["entry voice", "waiting", "click voice"]:
			harness.visit("hub")
			harness.visit()
			if reached != "entry voice":
				harness.wait_for_voice_end()
			if reached == "click voice":
				harness.click(harness.point_at("speaker"))
			var handle = harness.screen().music_handle
			inputs[input_name].call()
			harness.step()
			runner.assert_true(harness.module.current_screen == "hub" and not harness.host.sound_pool.is_active(handle), input_name + " leaves from " + reached)

func _test_options(runner: Node, harness: Harness) -> void:
	harness.enter_clock(4)
	var handle = harness.screen().music_handle
	var chord = EngineTestSupport.key_press(KEY_P)
	chord.ctrl_pressed = true
	harness.module.flow.handle_input(chord)
	harness.step()
	runner.assert_true(harness.module.flow.top_screen() != harness.screen() and not harness.host.sound_pool.is_active(handle), "Ctrl+P opens the board and stops the song")
	harness.module.handle_back()
	harness.step()
	runner.assert_true(harness.is_waiting() and harness.host.sound_pool.is_active(harness.screen().music_handle), "returning starts the song again")

func _test_picture(runner: Node, harness: Harness) -> void:
	var pixels = PackedByteArray([1, 2, 3, 4])
	harness.enter_clock(4)
	harness.module.session.set_painting(0, pixels)
	var handle = harness.screen().music_handle
	var picture = harness.open_picture()
	var drawings = harness.table().picture_drawings
	var painted = picture.marks.drawn.filter(func(mark): return mark.activity == drawings.activity).map(func(mark): return mark.frame)
	runner.assert_true(painted == [1], "slot 0 alone draws frame 1")
	runner.assert_true(harness.module.session.rounds(drawings.activity) == 1, "the saved painting raises the count")
	runner.assert_true(harness.host.sound_pool.is_active(handle) and harness.module.stage.palette_key == RrfAssets.PROGRESS_PICTURE_PALETTE, "the song keeps playing under the picture")
	harness.click(EXIT_POINT)
	harness.step()
	runner.assert_true(harness.picture() == null and harness.module.current_screen == "progress_clock" and harness.is_waiting(), "the click reaches nothing below")
	runner.assert_true(harness.module.stage.palette_key == RrfAssets.CLOCK_PALETTE and harness.host.sound_pool.is_active(handle), "the clock is back with its palette")
	harness.module.session.set_painting(3, pixels)
	var frames = harness.open_picture().marks.drawn.filter(func(mark): return mark.activity == drawings.activity).map(func(mark): return mark.frame)
	runner.assert_true(frames == [1, 3], "paintings show by saved slot")

func _test_picture_closing(runner: Node, harness: Harness) -> void:
	harness.enter_clock(48)
	var inputs = {
		"a click": func(): harness.click(EMPTY_POINT),
		"a key": func(): harness.press(KEY_A),
		"Escape": func(): harness.press(KEY_ESCAPE),
		"back": func(): harness.module.handle_back(),
	}
	for input_name in inputs:
		harness.open_picture()
		harness.press(KEY_ENTER)
		harness.step()
		runner.assert_true(harness.picture() != null, "Enter does not close the picture")
		inputs[input_name].call()
		harness.step()
		runner.assert_true(harness.picture() == null and harness.module.current_screen == "progress_clock", input_name + " closes the picture")

func _test_quiet(runner: Node, harness: Harness) -> void:
	harness.enter_clock(HALF_ROUNDS)
	var voice = harness.voice()
	harness.step(IDLE_TICKS)
	runner.assert_true(harness.voice() == voice and harness.is_waiting() and harness.host.sound_pool.playing_handles() == [harness.screen().music_handle], "no voice starts by itself")

static func _activities_under(marks: RrfProgressMarks, point: Vector2i) -> Array:
	var hits: Array = []
	for mark in marks.drawn:
		if mark.rect().has_point(point) and _is_drawn(mark, point) and not hits.has(mark.activity):
			hits.append(mark.activity)
	return hits

static func _is_drawn(mark: RrfProgressMarks.Mark, point: Vector2i) -> bool:
	var image = mark.sheet.atlas_texture.get_image()
	return image.get_pixelv(mark.sheet.cel_regions[mark.cel].position + point - mark.position).a > 0.0

static func _opaque_point(screen: RrfProgressClockScreen, mark: RrfProgressMarks.Mark) -> Vector2:
	var rect = mark.rect()
	for row_position in range(rect.position.y, rect.end.y):
		for column in range(rect.position.x, rect.end.x):
			var point = Vector2i(column, row_position)
			if screen.hotspots.spot_at(Vector2(point)) == "marks" and _is_drawn(mark, point):
				return Vector2(point)
	return Vector2(-1, -1)
