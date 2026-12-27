extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_jukebox/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const PLAYER_NAME = "Amy"
const BUTTON_COUNT = 7
const MODE_AFTER_HALL = 13
const OUTSIDE_POINT = Vector2(226, 181)

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func top():
		return module.flow.top_screen()

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_layout(runner)
	_test_buttons(runner)
	_test_songs(runner)
	_test_instruments(runner)
	_test_exits(runner)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	harness.module.replace_screen("dance_hall", 0)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_layout(runner: Node) -> void:
	var harness = _open(runner)
	var hall: RrkDanceHallScreen = harness.top()
	var ok = hall is RrkDanceHallScreen and hall.module.stage.background_key == RrkAssets.DANCE_HALL_BACKGROUND
	ok = ok and hall.dancer.placed_position() == RrkAssets.DANCE_HALL_DANCER_POSITION and hall.dancer.current_cel == RrkAssets.DANCE_HALL_DANCER_REST_CEL
	ok = ok and hall.table.placed_position() == Vector2i(208, 57) and hall.back_button.placed_position() == Vector2i(527, 389)
	ok = ok and hall.instruments.size() == 3 and hall.buttons.size() == BUTTON_COUNT and hall.bubbles.size() == 2
	for ii in hall.instruments.size():
		ok = ok and hall.instruments[ii].placed_position() == RrkAssets.DANCE_HALL_INSTRUMENT_POSITIONS[ii]
	for player in hall.buttons:
		ok = ok and player.placed_position() == RrkAssets.DANCE_HALL_BUTTON_ORIGIN
	ok = ok and hall.bubbles[0].placed_position() == Vector2i(424, 218) and hall.bubbles[1].placed_position() == Vector2i(139, 218)
	runner.assert_true(ok, "the hall places the dancer, table, instruments, bubbles, buttons, and Back")
	runner.assert_true(hall.played_clips == [RrkAssets.DANCE_HALL_INTRO_SOUND], "the hall introduction plays once at the start")
	_close(harness)

func _test_buttons(runner: Node) -> void:
	var harness = _open(runner)
	var hall: RrkDanceHallScreen = harness.top()
	runner.assert_true(hall.dancer.z_index > hall.table.z_index, "the dancer stands in front of the turntable")
	var ok = true
	for button in BUTTON_COUNT:
		var rect: Rect2i = RrkAssets.DANCE_HALL_BUTTON_RECTS[button]
		var found = ""
		for yy in range(rect.position.y, rect.end.y):
			for xx in range(rect.position.x, rect.end.x):
				if found == "" and hall.hotspots.spot_at(Vector2(xx, yy)) == RrkDanceHallScreen.button_spot(button):
					found = "x"
		ok = ok and found != ""
		ok = ok and RrkDanceHallRules.song_for(button).clip == RrkAssets.DANCE_HALL_SONGS[button].clip
	runner.assert_true(ok, "each button has opaque pixels inside its table rectangle")
	var outside = hall.hotspots.spot_at(OUTSIDE_POINT)
	runner.assert_true(not outside.begins_with(RrkDanceHallScreen.BUTTON_PREFIX), "the canvas corner outside every button shape picks no song")
	var opaque_count = 0
	for yy in range(181, 245):
		for xx in range(226, 414):
			if hall.hotspots.spot_at(Vector2(xx, yy)).begins_with(RrkDanceHallScreen.BUTTON_PREFIX):
				opaque_count += 1
	var rect_area = 0
	for rect in RrkAssets.DANCE_HALL_BUTTON_RECTS:
		rect_area += rect.get_area()
	runner.assert_true(opaque_count > 0 and opaque_count < rect_area, "the hit mask is per pixel, smaller than the rectangles")
	_close(harness)

func _spot_inside(hall: RrkDanceHallScreen, button: int) -> Vector2:
	var rect: Rect2i = RrkAssets.DANCE_HALL_BUTTON_RECTS[button]
	for yy in range(rect.position.y, rect.end.y):
		for xx in range(rect.position.x, rect.end.x):
			if hall.hotspots.spot_at(Vector2(xx, yy)) == RrkDanceHallScreen.button_spot(button):
				return Vector2(xx, yy)
	return Vector2(-1, -1)

func _test_songs(runner: Node) -> void:
	var harness = _open(runner)
	var hall: RrkDanceHallScreen = harness.top()
	var ok = true
	for button in BUTTON_COUNT:
		harness.click(_spot_inside(hall, button))
		harness.step(2)
		var song = RrkAssets.DANCE_HALL_SONGS[button]
		ok = ok and hall.played_songs.back() == song.clip and hall.dancer.sequence_name == song.dance and hall.table.sequence_name == "Go" and hall.is_song_playing()
	runner.assert_true(ok, "a click on each button starts its song and dance and the table")
	runner.assert_true(hall.played_songs.size() == BUTTON_COUNT, "each click played exactly one song")
	var first_handle = hall.song_handle
	harness.click(_spot_inside(hall, 0))
	harness.step(2)
	runner.assert_true(hall.song_handle != first_handle and hall.current_button == 0 and hall.dancer.sequence_name == "Dance4", "a click on another song replaces the playing one")
	hall.module.session.set_music_enabled(false)
	harness.step(2)
	runner.assert_true(hall.is_song_playing() and hall.dancer.playing, "the Music setting does not stop a song")
	hall.pool.finished.emit(hall.song_handle, "")
	runner.assert_true(not hall.is_song_playing() and hall.dancer.current_cel == RrkAssets.DANCE_HALL_DANCER_REST_CEL and not hall.table.playing and hall.current_button == -1, "when the song ends the dancer rests and the table stops")
	_close(harness)

func _test_instruments(runner: Node) -> void:
	var harness = _open(runner)
	var hall: RrkDanceHallScreen = harness.top()
	hall.choose_song(2)
	var ok = true
	for index in 3:
		harness.click(Vector2(hall.hotspots.spot_rect(RrkDanceHallScreen.instrument_spot(index)).get_center()))
		harness.step(2)
		ok = ok and hall.instruments[index].sequence_name == "Dance" and hall.instruments[index].playing
	runner.assert_true(ok and hall.is_song_playing(), "each instrument plays its sequence while a song plays")
	_close(harness)

func _test_exits(runner: Node) -> void:
	var harness = _open(runner)
	var hall: RrkDanceHallScreen = harness.top()
	hall.choose_song(1)
	var pool = hall.pool
	var song_handle = hall.song_handle
	var art = hall.players
	var played = pool.is_active(song_handle) and not art.is_empty()
	harness.click(Vector2(hall.hotspots.spot_rect(RrkDanceHallScreen.BACK_SPOT).get_center()))
	harness.step(CHANGE_TICKS)
	var campsite = harness.top()
	runner.assert_true(campsite is RrkCampsiteScreen and campsite.mode == MODE_AFTER_HALL, "Back goes to the campsite in mode 13")
	runner.assert_true(played and not pool.is_active(song_handle) and art.is_empty(), "leaving frees the song and the art")
	_close(harness)
	var escaped = _open(runner)
	escaped.press(KEY_ESCAPE)
	escaped.step(CHANGE_TICKS)
	runner.assert_true(escaped.top() is RrkCampsiteScreen and escaped.top().mode == MODE_AFTER_HALL, "Escape goes to the campsite in mode 13")
	_close(escaped)
	var backed = _open(runner)
	backed.module.handle_back()
	backed.step(CHANGE_TICKS)
	runner.assert_true(backed.top() is RrkCampsiteScreen, "the Android back goes to the campsite")
	_close(backed)
