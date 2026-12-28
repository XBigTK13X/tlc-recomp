extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const MIX_RATE = 22050
const LONG_TRACK_BYTES = 22050 * 5
const BRIEF_TRACK_BYTES = 2205
const FRAME_LIMIT = 600
const HOLD_FRAMES = 30
const REPLACE_AFTER_SECONDS = 0.2
const SETTLE_SECONDS = 0.1
const AUDIO_CLEANUP_FRAMES = 5

var _music: TlcMusicPlayer
var _finished: Array = []

func run(runner: Node) -> void:
	for test_name in [
		"_test_play_once", "_test_replace", "_test_stop", "_test_loop_ignored",
		"_test_mute", "_test_pause", "_test_sound_voices", "_test_host",
		"_test_seamless_loop", "_test_vorbis", "_test_hold", "_test_play_while_held", "_test_hold_and_pause", "_test_stop_while_held",
	]:
		_music = TlcMusicPlayer.new()
		runner.add_child(_music)
		_finished.clear()
		_music.finished.connect(func(handle, _key): _finished.append(handle))
		_music.register_stream("long", _track(LONG_TRACK_BYTES))
		_music.register_stream("brief", _track(BRIEF_TRACK_BYTES))
		await call(test_name, runner)
		_music.stop()
		await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
		runner.remove_child(_music)
		_music.free()

static func _track(byte_count: int) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	var data = PackedByteArray()
	data.resize(byte_count)
	stream.data = data
	return stream

func _wait_until(runner: Node, condition: Callable) -> void:
	for frame_index in FRAME_LIMIT:
		if condition.call():
			return
		await runner.get_tree().process_frame

func _test_play_once(runner: Node) -> void:
	var handle = _music.play("brief")
	runner.assert_true(_music.is_active(handle) and _music.current_key() == "brief" and _finished.is_empty(), "a track plays")
	await _wait_until(runner, func(): return _music.is_idle())
	await EngineTestSupport.wait_frames(runner, HOLD_FRAMES)
	runner.assert_true(_finished == [handle] and not _music.player.playing and not _music.is_active(handle), "a track finishes once and does not repeat")

func _test_replace(runner: Node) -> void:
	var first = _music.play("long")
	await _wait_until(runner, func(): return _music.position_seconds() > REPLACE_AFTER_SECONDS)
	var replaced_position = _music.position_seconds()
	var second = _music.play("long")
	runner.assert_true(_finished == [first] and _music.is_active(second) and not _music.is_active(first), "a new track replaces the current one")
	runner.assert_true(_music.position_seconds() < replaced_position, "the new track starts from the beginning")
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.assert_true(_finished == [first] and _music.is_active(second), "the replaced track does not end the new one")

func _test_stop(runner: Node) -> void:
	var handle = _music.play("long")
	_music.stop()
	_music.stop()
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.assert_true(_finished == [handle] and _music.is_idle() and _music.player.stream == null, "stop ends the track and reports it once")

func _test_loop_ignored(runner: Node) -> void:
	var looped = _track(BRIEF_TRACK_BYTES)
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_end = BRIEF_TRACK_BYTES
	var handle = _music.play_stream("looped", looped)
	await _wait_until(runner, func(): return _music.is_idle())
	runner.assert_true(_finished == [handle] and looped.loop_mode == AudioStreamWAV.LOOP_FORWARD, "a looping stream plays once and is left unchanged")

func _test_mute(runner: Node) -> void:
	var playing = _music.play("long")
	_music.set_muted(true)
	runner.assert_true(_music.is_active(playing) and is_zero_approx(_music.player.volume_linear) and _finished.is_empty(), "muting silences the track without ending it")
	_music.set_muted(false)
	runner.assert_true(_music.is_active(playing) and is_equal_approx(_music.player.volume_linear, 1.0), "unmuting restores the same track")
	_music.set_muted(true)
	var silent = _music.play("long")
	runner.assert_true(_finished == [playing, silent] and _music.is_idle() and not _music.is_active(silent), "a muted play completes at once and still replaces the current track")

func _test_pause(runner: Node) -> void:
	var handle = _music.play("long")
	await _wait_until(runner, func(): return _music.position_seconds() > 0.0)
	_music.pause()
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	var held = _music.position_seconds()
	await runner.get_tree().create_timer(0.3).timeout
	runner.assert_true(held > 0.0 and is_equal_approx(_music.position_seconds(), held) and _music.is_active(handle), "pause holds the position")
	_music.resume()
	await _wait_until(runner, func(): return _music.position_seconds() > held)
	runner.assert_true(_music.position_seconds() > held and _finished.is_empty(), "resume continues from the held position")
	_music.pause()
	var started_paused = _music.play("long")
	runner.assert_true(_music.is_paused() and _music.player.stream_paused and _music.is_active(started_paused), "a track started while paused stays held")

func _test_sound_voices(runner: Node) -> void:
	var pool = TlcSoundPool.new()
	runner.add_child(pool)
	pool.register_stream("long", _track(LONG_TRACK_BYTES))
	var track = _music.play("long")
	var voices: Array[int] = []
	for ii in TlcSoundPool.VOICE_COUNT:
		voices.append(pool.play("long"))
	runner.assert_true(pool.playing_handles() == voices and pool.queued_handles().is_empty() and _music.is_active(track), "music takes no sound voice")
	pool.stop_all()
	runner.assert_true(_music.is_active(track), "stopping sounds leaves the music playing")
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.remove_child(pool)
	pool.free()

func _test_host(runner: Node) -> void:
	var host = TlcGameHost.new("engine_music_test", null, null, Vector2i(640, 480))
	runner.add_child(host)
	host.pause()
	var music = host.use_music_player()
	runner.assert_true(music == host.use_music_player() and music.is_paused(), "the host owns one music player, paused when the host already is")
	host.resume()
	runner.assert_true(not music.is_paused(), "the music resumes with the host")
	music.register_stream("long", _track(LONG_TRACK_BYTES))
	var handle = music.play("long")
	host.pause()
	runner.assert_true(music.is_paused() and music.player.stream_paused, "the music pauses with the host")
	host.stop()
	runner.assert_true(not music.is_active(handle), "stopping the host stops the music")
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.remove_child(host)
	host.free()

func _test_seamless_loop(runner: Node) -> void:
	var source = _track(BRIEF_TRACK_BYTES)
	_music.play_stream("brief", source, true)
	runner.assert_true(_music.player.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "a loop restarts from the end signal by default")
	_music.seamless_loops = true
	var handle = _music.play_stream("brief", source, true)
	var looped: AudioStreamWAV = _music.player.stream
	runner.assert_true(looped.loop_mode == AudioStreamWAV.LOOP_FORWARD and looped.loop_begin == 0 and looped.loop_end == BRIEF_TRACK_BYTES, "a seamless loop repeats the whole track sample for sample")
	runner.assert_true(source.loop_mode == AudioStreamWAV.LOOP_DISABLED and _music.is_looping(), "a seamless loop leaves the source stream unchanged")
	_finished.clear()
	await runner.get_tree().create_timer(0.3).timeout
	runner.assert_true(_finished.is_empty() and _music.is_active(handle) and _music.player.playing, "a seamless loop does not end")
	var once = _music.play_stream("brief", source)
	runner.assert_true(_music.player.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "a track that does not loop still plays once")
	await _wait_until(runner, func(): return _music.is_idle())
	runner.assert_true(_finished.back() == once, "a track that does not loop still finishes")

func _test_vorbis(runner: Node) -> void:
	var pack = EngineTestSupport.fixture_pack()
	var source: AudioStreamOggVorbis = pack.sound(EngineTestSupport.FIXTURE_TONE_2048_FRAMES)
	_music.seamless_loops = true
	var handle = _music.play_stream("tone", source, true)
	await runner.get_tree().create_timer(0.3).timeout
	runner.assert_true(_music.is_active(handle) and _music.player.playing and _finished.is_empty() and not source.loop, "a seamless Vorbis loop does not end and leaves the source unchanged")
	_finished.clear()
	source.loop = true
	var once = _music.play_stream("tone", source)
	await _wait_until(runner, func(): return _music.is_idle())
	runner.assert_true(_finished == [handle, once] and source.loop, "a looping Vorbis stream plays once when no loop is asked for")
	pack.close()

func _test_hold(runner: Node) -> void:
	var handle = _music.play("long")
	await _wait_until(runner, func(): return _music.position_seconds() > 0.0)
	_music.set_held(true)
	await runner.get_tree().create_timer(SETTLE_SECONDS).timeout
	var held = _music.position_seconds()
	await runner.get_tree().create_timer(0.3).timeout
	runner.assert_true(_music.is_held() and held > 0.0 and is_equal_approx(_music.position_seconds(), held) and _music.is_active(handle), "a hold keeps the position")
	runner.assert_true(not _music.is_paused(), "a hold is not the host's pause")
	_music.set_held(false)
	await _wait_until(runner, func(): return _music.position_seconds() > held)
	runner.assert_true(not _music.is_held() and _music.position_seconds() > held and _finished.is_empty(), "releasing the hold continues from the same position")

func _test_play_while_held(runner: Node) -> void:
	_music.set_held(true)
	var handle = _music.play("long", true)
	await runner.get_tree().create_timer(0.3).timeout
	runner.assert_true(handle != TlcMusicPlayer.NO_HANDLE and _music.is_active(handle) and _finished.is_empty(), "a track started while held has a valid handle")
	runner.assert_true(not _music.player.playing and is_zero_approx(_music.position_seconds()), "a track started while held waits at its start")
	_music.pause()
	_music.set_held(false)
	runner.assert_true(not _music.player.playing and _music.is_active(handle), "a waiting track does not start under the host's pause")
	_music.resume()
	await _wait_until(runner, func(): return _music.position_seconds() > 0.0)
	runner.assert_true(_music.position_seconds() > 0.0 and _music.is_active(handle), "the waiting track starts on release")

func _test_hold_and_pause(runner: Node) -> void:
	_music.play("long")
	await _wait_until(runner, func(): return _music.position_seconds() > 0.0)
	for host_resumes_first in [true, false]:
		_music.set_held(true)
		_music.pause()
		if host_resumes_first:
			_music.resume()
		else:
			_music.set_held(false)
		await runner.get_tree().create_timer(SETTLE_SECONDS).timeout
		var held = _music.position_seconds()
		await runner.get_tree().create_timer(0.2).timeout
		runner.assert_true(_music.player.stream_paused and is_equal_approx(_music.position_seconds(), held), "the track waits for both the host and the switch")
		if host_resumes_first:
			_music.set_held(false)
		else:
			_music.resume()
		await _wait_until(runner, func(): return _music.position_seconds() > held)
		runner.assert_true(_music.position_seconds() > held, "the track continues once neither holds it")

func _test_stop_while_held(runner: Node) -> void:
	var handle = _music.play("long")
	_music.set_held(true)
	_music.stop()
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.assert_true(_finished == [handle] and _music.is_idle() and _music.player.stream == null, "a held track stops and is reported once")
	var next = _music.play("long")
	runner.assert_true(_music.is_held() and not _music.player.playing and _music.is_active(next), "the switch stays on for the next track")
