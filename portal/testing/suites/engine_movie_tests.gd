extends RefCounted

const ENTRY = "movies/test.ogv"
const SILENT_ENTRY = "movies/silent.ogv"
const CLIP_SECONDS = 1
const MAX_WAIT_FRAMES = 600

var _scratch = ""

func run(runner: Node) -> void:
	_scratch = ProjectSettings.globalize_path("user://movie_test")
	DirAccess.make_dir_recursive_absolute(_scratch)
	var clip_path = _scratch.path_join("clip.ogv")
	var exit_code = OS.execute("ffmpeg", [
		"-y", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc=size=64x48:rate=8:duration=" + str(CLIP_SECONDS),
		"-f", "lavfi", "-i", "sine=frequency=440:duration=" + str(CLIP_SECONDS),
		"-c:v", "libtheora", "-q:v", "4", "-c:a", "libvorbis", "-shortest", clip_path,
	])
	if exit_code != 0 or not FileAccess.file_exists(clip_path):
		print("SKIP: engine_movie_tests needs ffmpeg with libtheora and libvorbis")
		return
	var silent_path = _scratch.path_join("silent.ogv")
	var silent_exit_code = OS.execute("ffmpeg", [
		"-y", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc=size=64x48:rate=8:duration=" + str(CLIP_SECONDS),
		"-c:v", "libtheora", "-q:v", "4", silent_path,
	])
	runner.assert_true(silent_exit_code == 0, "ffmpeg writes the silent clip")
	var pack = _make_pack({ENTRY: clip_path, SILENT_ENTRY: silent_path})
	_test_cache(runner, pack)
	var tests: Array[Callable] = [_test_missing, _test_finish, _test_skip, _test_pause, _test_start, _test_silent, _test_sequence, _test_sequence_after_skip, _test_endings, _test_black_sequence, _test_leaving, _test_in_stage, _test_stage_freed]
	var finished_count = [0]
	for test in tests:
		_run_test(test, runner, pack, finished_count)
	while finished_count[0] < tests.size():
		await runner.get_tree().process_frame
	pack.close()

func _run_test(test: Callable, runner: Node, pack: TlcPack, finished_count: Array) -> void:
	await test.call(runner, pack)
	finished_count[0] += 1

func _make_pack(clip_paths: Dictionary) -> TlcPack:
	var pack_path = _scratch.path_join("movie.tlczip")
	var writer = ZIPPacker.new()
	writer.open(pack_path)
	writer.start_file(TlcPack.MANIFEST_ENTRY)
	writer.write_file(JSON.stringify({"format_version": 1, "game_id": "movie_test"}).to_utf8_buffer())
	writer.close_file()
	for entry in clip_paths:
		writer.start_file(entry)
		writer.write_file(FileAccess.get_file_as_bytes(clip_paths[entry]))
		writer.close_file()
	writer.close()
	var pack = TlcPack.open_path(pack_path)
	pack.cache_directory = _scratch.path_join("cache")
	return pack

func _wait_until(runner: Node, condition: Callable) -> void:
	var waited = 0
	while not condition.call() and waited < MAX_WAIT_FRAMES:
		await runner.get_tree().process_frame
		waited += 1

func _new_player(runner: Node) -> TlcMoviePlayer:
	var player = TlcMoviePlayer.new()
	runner.add_child(player)
	return player

func _test_cache(runner: Node, pack: TlcPack) -> void:
	var cached = pack.cache_entry(ENTRY)
	runner.assert_true(not cached.is_empty() and FileAccess.file_exists(cached), "cache_entry writes the pack entry to the cache directory")
	var modified = FileAccess.get_modified_time(cached)
	runner.assert_true(pack.cache_entry(ENTRY) == cached and FileAccess.get_modified_time(cached) == modified, "cache_entry is idempotent")
	runner.assert_true(FileAccess.get_file_as_bytes(cached) == pack.read_entry(ENTRY), "the cached file holds the entry bytes")
	runner.assert_true(pack.cache_entry("movies/none.ogv").is_empty(), "cache_entry of a missing entry is empty")

func _test_missing(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	player.play(pack, "movies/none.ogv")
	runner.assert_true(fired[0] == 1 and not player.is_playing(), "a missing movie entry emits finished at once")
	player.free()

func _test_finish(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	player.play(pack, ENTRY)
	runner.assert_true(player.is_playing() and player.visible, "play starts the movie and shows the player")
	await _wait_until(runner, func(): return player.video_size() != Vector2.ZERO or fired[0] > 0)
	var video_size = player.video_size()
	runner.assert_true(video_size == Vector2(64, 48), "the video texture reports the clip size for scaling, got " + str(video_size))
	await _wait_until(runner, func(): return fired[0] > 0)
	runner.assert_true(fired[0] == 1 and not player.is_playing() and not player.visible, "finished fires once after the clip")
	player.free()

func _test_skip(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	player.skip()
	runner.assert_true(fired[0] == 0, "skip with no movie playing emits nothing")
	player.play(pack, ENTRY)
	await runner.get_tree().process_frame
	player.skip()
	player.skip()
	runner.assert_true(fired[0] == 1 and not player.is_playing(), "skip fires finished early, once")
	for frame_index in 5:
		await runner.get_tree().process_frame
	runner.assert_true(fired[0] == 1, "a skipped movie does not fire finished again")
	player.free()

func _test_pause(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	player.play(pack, ENTRY)
	await _wait_until(runner, func(): return player.position_seconds() > 0.1)
	player.pause()
	await runner.get_tree().process_frame
	var held = player.position_seconds()
	for frame_index in 10:
		await runner.get_tree().process_frame
	runner.assert_true(is_equal_approx(player.position_seconds(), held) and player.is_playing(), "pause holds the position")
	player.resume()
	await _wait_until(runner, func(): return player.position_seconds() > held + 0.05 or not player.is_playing())
	runner.assert_true(player.position_seconds() > held or not player.is_playing(), "resume continues playback")
	player.skip()
	player.free()

func _wait_for_picture(runner: Node, player: TlcMoviePlayer) -> void:
	await _wait_until(runner, func(): return player.has_picture())

func _uncovered(player: TlcMoviePlayer) -> bool:
	return not player.shows_black() and player.held_frame() == null

func _test_start(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	player.play(pack, ENTRY)
	runner.assert_true(not player.has_picture() and player.player.self_modulate.a == 0.0 and _uncovered(player), "nothing is drawn before the first picture")
	await _wait_for_picture(runner, player)
	runner.assert_true(player.has_picture() and player.player.self_modulate.a == 1.0 and _uncovered(player), "the movie is drawn from its first picture")
	player.release()
	player.free()

func _test_silent(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var fired = [0]
	var covered = []
	player.finished.connect(func():
		fired[0] += 1
		covered.append(player.visible and player.held_frame() != null)
	)
	player.play(pack, SILENT_ENTRY)
	await _wait_for_picture(runner, player)
	runner.assert_true(player.has_picture(), "a clip with no audio track shows a picture")
	await _wait_until(runner, func(): return fired[0] > 0)
	runner.assert_true(fired[0] == 1 and not player.is_playing() and not player.visible, "a clip with no audio track finishes once")
	runner.assert_true(covered == [true], "the screen stays covered while the finished handler sets up the next screen")
	player.free()

func _test_sequence(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var order = [SILENT_ENTRY, ENTRY]
	var earlier = []
	var covered = []
	var fired = [0]
	player.finished.connect(func():
		fired[0] += 1
		if order.is_empty():
			return
		earlier.append(player.player.get_video_texture())
		player.play(pack, order.pop_front())
		covered.append(player.visible and not player.has_picture() and player.held_frame() == earlier.back())
	)
	player.play(pack, order.pop_front())
	await _wait_until(runner, func(): return fired[0] == 1)
	runner.assert_true(covered == [true] and player.is_playing(), "the next movie starts over the earlier movie's last frame")
	await _wait_for_picture(runner, player)
	runner.assert_true(_uncovered(player), "the held frame goes away with the next movie's first picture")
	await _wait_until(runner, func(): return fired[0] == 2)
	runner.assert_true(not player.is_playing() and not player.visible and _uncovered(player), "the player hides after the last movie of a sequence")
	player.free()

func _test_sequence_after_skip(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var order = [SILENT_ENTRY]
	var covered = []
	player.finished.connect(func():
		if order.is_empty():
			return
		player.play(pack, order.pop_front())
		covered.append(player.visible and player.shows_black() and player.held_frame() == null)
	)
	player.play(pack, ENTRY)
	await _wait_for_picture(runner, player)
	player.skip()
	runner.assert_true(covered == [true] and player.is_playing(), "the movie after a skipped one starts over black")
	player.release()
	player.play(pack, ENTRY)
	await _wait_for_picture(runner, player)
	player.play(pack, SILENT_ENTRY)
	runner.assert_true(player.visible and player.shows_black(), "replacing a playing movie goes through black")
	player.release()
	player.free()

func _test_endings(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.HOLD)
	var texture = player.player.get_video_texture()
	await _wait_until(runner, func(): return fired[0] == 1)
	runner.assert_true(player.visible and player.held_frame() == texture and not player.is_playing(), "HOLD keeps the last frame")
	player.skip()
	runner.assert_true(fired[0] == 1 and player.held_frame() == texture, "skip after the end changes nothing")
	player.play(pack, ENTRY, TlcMoviePlayer.Ending.HOLD)
	runner.assert_true(player.held_frame() == texture, "a held frame stays until the next movie has a picture")
	await _wait_for_picture(runner, player)
	player.skip()
	runner.assert_true(fired[0] == 2 and player.visible and player.shows_black() and player.held_frame() == null, "a skip gives black")
	player.release()
	runner.assert_true(fired[0] == 2 and not player.visible and _uncovered(player), "release frees the screen without finished")
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.BLACK)
	await _wait_until(runner, func(): return fired[0] == 3)
	runner.assert_true(player.visible and player.shows_black() and player.held_frame() == null, "BLACK holds black after the end")
	player.play(pack, "movies/none.ogv")
	runner.assert_true(fired[0] == 4 and not player.visible and _uncovered(player), "a missing movie with no ending frees the screen")
	player.free()

func _test_black_sequence(runner: Node, pack: TlcPack) -> void:
	var player = _new_player(runner)
	var order = [ENTRY, SILENT_ENTRY]
	var covered = []
	var fired = [0]
	player.finished.connect(func():
		fired[0] += 1
		if order.is_empty():
			return
		player.play(pack, order.pop_front(), TlcMoviePlayer.Ending.BLACK)
		covered.append(player.visible and player.shows_black() and player.held_frame() == null)
	)
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.BLACK)
	await _wait_for_picture(runner, player)
	await _wait_until(runner, func(): return fired[0] == 1)
	runner.assert_true(covered == [true] and player.is_playing(), "after a finished BLACK movie the next one starts over black")
	await _wait_for_picture(runner, player)
	runner.assert_true(player.has_picture() and _uncovered(player), "the next movie's first picture replaces the black")
	player.skip()
	runner.assert_true(covered == [true, true] and player.is_playing(), "after a skipped BLACK movie the next one starts over black")
	await _wait_for_picture(runner, player)
	await _wait_until(runner, func(): return fired[0] == 3)
	runner.assert_true(not player.is_playing() and player.visible and player.shows_black() and player.held_frame() == null, "a BLACK sequence ends in black")
	player.release()
	runner.assert_true(fired[0] == 3 and not player.visible and _uncovered(player), "release after a BLACK sequence frees the screen")
	player.free()

func _test_leaving(runner: Node, pack: TlcPack) -> void:
	var host = TlcGameHost.new("movie_test", null, null, Vector2i(640, 480))
	runner.add_child(host)
	var player = host.use_movie_player()
	var fired = [0]
	player.finished.connect(func():
		fired[0] += 1
		player.play(pack, ENTRY)
	)
	player.play(pack, SILENT_ENTRY)
	await _wait_for_picture(runner, player)
	host.stop()
	runner.assert_true(fired[0] == 0 and not player.is_playing() and not player.visible, "leaving during a movie starts no further movie")
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.HOLD)
	for connection in player.finished.get_connections():
		player.finished.disconnect(connection["callable"])
	await _wait_until(runner, func(): return not player.is_playing())
	host.stop()
	runner.assert_true(not player.visible and _uncovered(player) and not player.player.is_playing(), "leaving between two movies frees the screen")
	host.free()

func _new_stage(runner: Node, pack: TlcPack) -> TlcStage:
	var stage = TlcStage.create(pack)
	stage.native_size = Vector2i(640, 480)
	runner.add_child(stage)
	return stage

func _test_in_stage(runner: Node, pack: TlcPack) -> void:
	var stage = _new_stage(runner, pack)
	var player = _new_player(runner)
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.HOLD, stage)
	var surface = player.stage_surface()
	var order = [stage.background.get_index(), surface.get_index(), stage.stamp_layer.get_index(), stage.actor_layer.get_index()]
	runner.assert_true(surface.get_parent() == stage and order == [0, 1, 2, 3], "the movie is drawn above the background and below stamps and actors, got " + str(order))
	runner.assert_true(surface.size == Vector2(640, 480) and surface.material == null and not surface.use_parent_material, "the movie fills the stage in its own colors")
	runner.assert_true(not surface.visible, "the stage shows through before the first picture")
	await _wait_for_picture(runner, player)
	var texture = player.player.get_video_texture()
	runner.assert_true(surface.visible and surface.texture == texture and player.player.modulate.a == 0.0, "the picture is drawn in the stage and not on top")
	await _wait_until(runner, func(): return fired[0] == 1)
	runner.assert_true(surface.visible and surface.texture == texture and player.held_frame() == texture and not player.shows_black(), "the last frame stays in the stage")
	player.release()
	runner.assert_true(not surface.visible and surface.is_queued_for_deletion() and player.stage_surface() == null, "release takes the movie out of the stage")
	player.play(pack, SILENT_ENTRY, TlcMoviePlayer.Ending.HOLD)
	await _wait_for_picture(runner, player)
	runner.assert_true(player.stage_surface() == null and player.player.modulate.a == 1.0, "the next movie is on top again")
	player.release()
	player.play(pack, ENTRY, TlcMoviePlayer.Ending.HOLD, stage)
	await _wait_for_picture(runner, player)
	player.skip()
	runner.assert_true(player.shows_black() and not player.stage_surface().visible, "a skip in the stage gives black over everything")
	player.free()
	stage.free()

func _test_stage_freed(runner: Node, pack: TlcPack) -> void:
	var host = TlcGameHost.new("movie_test", null, null, Vector2i(640, 480))
	runner.add_child(host)
	var player = host.use_movie_player()
	var fired = [0]
	player.finished.connect(func(): fired[0] += 1)
	var stage = _new_stage(runner, pack)
	player.play(pack, ENTRY, TlcMoviePlayer.Ending.HOLD, stage)
	await _wait_for_picture(runner, player)
	stage.free()
	runner.assert_true(fired[0] == 0 and not player.is_playing() and not player.visible and player.stage_surface() == null, "freeing the stage stops its movie")
	var earlier = _new_stage(runner, pack)
	var later = _new_stage(runner, pack)
	player.play(pack, ENTRY, TlcMoviePlayer.Ending.HOLD, earlier)
	await _wait_for_picture(runner, player)
	player.skip()
	player.play(pack, ENTRY, TlcMoviePlayer.Ending.HOLD, later)
	earlier.queue_free()
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	runner.assert_true(player.is_playing() and player.stage_surface().get_parent() == later, "a screen change keeps the movie of the new stage")
	host.stop()
	runner.assert_true(not player.visible and player.stage_surface() == null and not player.player.is_playing(), "stopping the host takes the movie out of the stage")
	later.free()
	host.free()
