extends RefCounted

const ENTRY = "movies/test.ogv"
const CLIP_SECONDS = 1
const MAX_WAIT_FRAMES = 600

var _scratch = ""

func run(runner: Node) -> void:
	_scratch = ProjectSettings.globalize_path("res://").path_join("../work/scratch/movie_test").simplify_path()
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
	var pack = _make_pack(clip_path)
	_test_cache(runner, pack)
	await _test_missing(runner, pack)
	await _test_finish(runner, pack)
	await _test_skip(runner, pack)
	await _test_pause(runner, pack)
	pack.close()

func _make_pack(clip_path: String) -> TlcPack:
	var pack_path = _scratch.path_join("movie.tlczip")
	var writer = ZIPPacker.new()
	writer.open(pack_path)
	writer.start_file(TlcPack.MANIFEST_ENTRY)
	writer.write_file(JSON.stringify({"format_version": 1, "game_id": "movie_test"}).to_utf8_buffer())
	writer.close_file()
	writer.start_file(ENTRY)
	writer.write_file(FileAccess.get_file_as_bytes(clip_path))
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
