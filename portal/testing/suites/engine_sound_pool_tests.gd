extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const LONG_CLIP_BYTES = 22050 * 5
const BRIEF_CLIP_BYTES = 2205
const MIX_RATE = 22050
const LOW_MIX_RATE = 11025
const TINY_CLIP_BYTES = 100
const NATURAL_FINISH_FRAME_LIMIT = 600
const AUDIO_CLEANUP_FRAMES = 5
const PAUSE_PROBE_MS = 100
const VORBIS_LOOP_SECONDS = 0.4

var _pool: TlcSoundPool
var _finished_handles: Array = []

func run(runner: Node) -> void:
	for test_name in [
		"_test_six_voices_then_queue", "_test_queue_order", "_test_stop_playing", "_test_stop_queued",
		"_test_stop_all", "_test_mute", "_test_mute_drops_queued", "_test_pause",
		"_test_natural_finish", "_test_native_clips", "_test_sequence_await", "_test_sequence_cancel", "_test_host",
		"_test_sixteen_voices", "_test_volume", "_test_loop", "_test_vorbis", "_test_rewritten_rate",
		"_test_interrupt_lower", "_test_interrupt_equal", "_test_refuse", "_test_loop_survives_effect", "_test_position",
	]:
		_pool = TlcSoundPool.new()
		runner.add_child(_pool)
		_finished_handles.clear()
		_pool.finished.connect(func(handle, _key): _finished_handles.append(handle))
		_pool.register_stream("long", _clip(LONG_CLIP_BYTES))
		_pool.register_stream("brief", _clip(BRIEF_CLIP_BYTES))
		await call(test_name, runner)
		_pool.stop_all()
		await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
		runner.remove_child(_pool)
		_pool.free()

static func _clip(byte_count: int) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	var data = PackedByteArray()
	data.resize(byte_count)
	stream.data = data
	return stream

func _play_many(count: int, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT) -> Array[int]:
	var handles: Array[int] = []
	for ii in count:
		handles.append(_pool.play("long", category))
	return handles

func _busy_player_count() -> int:
	return _pool.players.filter(func(player): return player.stream != null).size()

func _test_six_voices_then_queue(runner: Node) -> void:
	var handles = _play_many(7)
	runner.assert_true(_pool.playing_handles() == handles.slice(0, 6) and _busy_player_count() == 6, "six clips play together")
	runner.assert_true(_pool.queued_handles() == [handles[6]] and _pool.is_active(handles[6]) and _finished_handles.is_empty(), "the seventh waits without cutting a voice")
	_pool.players[2].finished.emit()
	runner.assert_true(_finished_handles == [handles[2]] and _pool.playing_handles().has(handles[6]) and _pool.queued_handles().is_empty(), "the seventh starts when one finishes")
	runner.assert_true(not _pool.is_active(handles[2]) and _busy_player_count() == 6, "the finished handle is no longer active")

func _test_queue_order(runner: Node) -> void:
	var handles = _play_many(9)
	_pool.stop(handles[4])
	runner.assert_true(_pool.playing_handles().has(handles[6]) and _pool.queued_handles() == handles.slice(7), "queued clips start in request order")

func _test_stop_playing(runner: Node) -> void:
	var handles = _play_many(2)
	_pool.stop(handles[0])
	_pool.stop(handles[0])
	runner.assert_true(_pool.playing_handles() == [handles[1]] and _finished_handles == [handles[0]], "stop ends only the named clip and reports it once")

func _test_stop_queued(runner: Node) -> void:
	var handles = _play_many(8)
	_pool.stop(handles[6])
	runner.assert_true(_finished_handles == [handles[6]] and _pool.queued_handles() == [handles[7]], "stopping a queued clip reports it finished")
	_pool.stop(handles[0])
	runner.assert_true(_pool.playing_handles().has(handles[7]) and not _pool.playing_handles().has(handles[6]), "a stopped queued clip never starts")

func _test_stop_all(runner: Node) -> void:
	var handles = _play_many(8)
	_pool.stop_all()
	runner.assert_true(_finished_handles == handles and _pool.is_idle() and _pool.queued_handles().is_empty() and _busy_player_count() == 0, "stop_all ends every clip and starts no queued one")

func _test_mute(runner: Node) -> void:
	_pool.set_category_muted(TlcSoundChannel.Category.SPEECH, true)
	var effect = _pool.play("long", TlcSoundChannel.Category.EFFECT)
	var speech = _pool.play("long", TlcSoundChannel.Category.SPEECH)
	runner.assert_true(_finished_handles == [speech] and _pool.playing_handles() == [effect] and not _pool.is_active(speech), "muted speech completes at once and takes no voice")
	_pool.set_category_muted(TlcSoundChannel.Category.SPEECH, false)
	_pool.set_category_muted(TlcSoundChannel.Category.EFFECT, true)
	var muted_effect = _pool.play("long", TlcSoundChannel.Category.EFFECT)
	var heard_speech = _pool.play("long", TlcSoundChannel.Category.SPEECH)
	runner.assert_true(_finished_handles == [speech, muted_effect] and _pool.is_active(heard_speech), "effects mute independently of speech")

func _test_mute_drops_queued(runner: Node) -> void:
	_play_many(6)
	var queued_speech = _pool.play("long", TlcSoundChannel.Category.SPEECH)
	var queued_effect = _pool.play("long", TlcSoundChannel.Category.EFFECT)
	_pool.set_category_muted(TlcSoundChannel.Category.SPEECH, true)
	runner.assert_true(_finished_handles == [queued_speech] and _pool.queued_handles() == [queued_effect], "muting completes queued clips of that category at once")

func _test_pause(runner: Node) -> void:
	var handles = _play_many(5)
	_pool.pause()
	handles.append(_pool.play("long"))
	runner.assert_true(_pool.is_paused() and _pool.players.all(func(player): return player.stream_paused), "pause holds every voice, including one started while paused")
	_pool.resume()
	runner.assert_true(not _pool.is_paused() and not _pool.players.any(func(player): return player.stream_paused), "resume releases every voice")

func _test_natural_finish(runner: Node) -> void:
	var handle = _pool.play("brief")
	for frame_index in NATURAL_FINISH_FRAME_LIMIT:
		if not _pool.is_active(handle):
			break
		await runner.get_tree().process_frame
	runner.assert_true(_finished_handles == [handle] and _pool.is_idle(), "a clip that plays out frees its voice")

func _test_native_clips(runner: Node) -> void:
	var low_rate = _clip(TINY_CLIP_BYTES)
	low_rate.mix_rate = LOW_MIX_RATE
	var wide = _clip(LONG_CLIP_BYTES)
	wide.format = AudioStreamWAV.FORMAT_16_BITS
	var tiny = _pool.play_stream("low_rate", low_rate)
	_pool.play_stream("wide", wide)
	runner.assert_true(_pool.players[0].stream.mix_rate == LOW_MIX_RATE and _pool.players[1].stream.format == AudioStreamWAV.FORMAT_16_BITS and _pool.players[1].stream.mix_rate == MIX_RATE, "a voice keeps the rate and format of its clip")
	for frame_index in NATURAL_FINISH_FRAME_LIMIT:
		if not _pool.is_active(tiny):
			break
		await runner.get_tree().process_frame
	runner.assert_true(_finished_handles == [tiny], "a 100 byte clip plays on a voice and finishes")

func _test_sequence_await(runner: Node) -> void:
	var sequence = TlcSequence.create(TlcClock.new(), null)
	var handles = _play_many(7)
	var results: Array = []
	var wait_for_queued = func():
		results.append(await sequence.until_voice_done(_pool, handles[6]))
	wait_for_queued.call()
	_pool.stop(handles[0])
	sequence.clock.step_ticks(1)
	runner.assert_true(results.is_empty(), "the await covers both the queued and the playing time")
	_pool.stop(handles[6])
	sequence.clock.step_ticks(1)
	runner.assert_true(results == [true] and sequence.pending_step_count() == 0, "the await resumes on the first tick after its handle finishes")
	runner.assert_true(await sequence.until_voice_done(_pool, handles[0]), "a finished handle completes immediately")
	sequence.clock.free()

func _test_sequence_cancel(runner: Node) -> void:
	var sequence = TlcSequence.create(TlcClock.new(), null)
	var handle = _pool.play("long")
	var results: Array = []
	var wait_for_voice = func():
		results.append(await sequence.until_voice_done(_pool, handle))
	wait_for_voice.call()
	sequence.cancel()
	runner.assert_true(results == [false] and _pool.is_active(handle), "cancel resumes the await with false and leaves the clip to the caller")
	sequence.clock.free()

func _test_sixteen_voices(runner: Node) -> void:
	runner.assert_true(_pool.voice_count == 6 and _pool.players.size() == 6, "the default is six voices")
	_pool.voice_count = 16
	var handles = _play_many(17)
	runner.assert_true(_pool.players.size() == 16 and _pool.playing_handles() == handles.slice(0, 16) and _busy_player_count() == 16, "sixteen clips play together")
	runner.assert_true(_pool.queued_handles() == [handles[16]], "the seventeenth queues")
	_pool.voice_count = 8
	runner.assert_true(_pool.voice_count == 16, "the count cannot change while clips play")

func _test_volume(runner: Node) -> void:
	var quiet = _pool.play("long", TlcSoundChannel.Category.EFFECT, TlcSoundPool.descriptor_volume_db(-600))
	var normal = _pool.play("long")
	runner.assert_true(is_equal_approx(_pool.players[0].volume_db, -6.0) and is_equal_approx(_pool.players[1].volume_db, 0.0), "volume scales only its own voice")
	runner.assert_true(TlcSoundPool.descriptor_volume_db(-9999) == TlcSoundPool.SILENT_DB and TlcSoundPool.descriptor_volume_db(0) == 0.0, "descriptor hundredths clamp to the audible range")
	_pool.stop(quiet)
	runner.assert_true(is_equal_approx(_pool.players[0].volume_db, 0.0) and _pool.is_active(normal), "a released voice returns to full volume")

func _registered_brief() -> AudioStreamWAV:
	return _pool._registered_streams["brief"]

func _test_loop(runner: Node) -> void:
	var handle = _pool.play("brief", TlcSoundChannel.Category.EFFECT, 0.0, true)
	var stream: AudioStreamWAV = _pool.players[0].stream
	runner.assert_true(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end == BRIEF_CLIP_BYTES, "a loop plays the whole clip forward")
	runner.assert_true(_pool.players[0].stream != _registered_brief(), "the registered stream is copied")
	runner.assert_true(_pool.is_active(handle), "a looping clip stays active until stopped")
	_pool.play("brief")
	var plain: AudioStreamWAV = _pool.players[1].stream
	_pool.stop(handle)
	runner.assert_true(not _pool.is_active(handle) and _finished_handles.has(handle), "stop ends a loop")
	runner.assert_true(plain.loop_mode == AudioStreamWAV.LOOP_DISABLED, "other clips do not loop")

func _test_vorbis(runner: Node) -> void:
	var pack = EngineTestSupport.fixture_pack()
	_pool.pack = pack
	var key = EngineTestSupport.FIXTURE_TONE_2048_FRAMES
	var looping = _pool.play(key, TlcSoundChannel.Category.EFFECT, 0.0, true)
	var once = _pool.play(key)
	runner.assert_true(_pool.players[0].stream.loop and not pack.sound(key).loop, "a Vorbis loop leaves the pack's stream unchanged")
	await runner.get_tree().create_timer(VORBIS_LOOP_SECONDS).timeout
	runner.assert_true(_finished_handles == [once] and _pool.is_active(looping) and _pool.players[0].playing, "a Vorbis clip finishes once while its loop keeps playing")
	_pool.stop(looping)
	_pool.pack = null
	pack.close()

func _test_rewritten_rate(runner: Node) -> void:
	var stream = _clip(22255)
	stream.mix_rate = 22255
	runner.assert_true(absf(stream.get_length() - 1.0) < 0.001, "a 22255 Hz clip is one second for 22255 samples")
	_pool.register_stream("odd", stream)
	var handle = _pool.play("odd")
	runner.assert_true(_pool.players[0].stream.mix_rate == 22255 and _pool.is_active(handle), "the pool plays it at its own rate")

func _play_ranked(priorities: Array) -> Array[int]:
	_pool.priority_interrupts = true
	_pool.voice_count = priorities.size()
	var handles: Array[int] = []
	for priority in priorities:
		handles.append(_pool.play("long", TlcSoundChannel.Category.EFFECT, 0.0, false, priority))
	return handles

func _play_at(priority: int, loop: bool = false) -> int:
	return _pool.play("long", TlcSoundChannel.Category.EFFECT, 0.0, loop, priority)

func _test_interrupt_lower(runner: Node) -> void:
	var handles = _play_ranked([10, 5, 30, 6])
	var newest = _play_at(10)
	runner.assert_true(_finished_handles == [handles[1]] and _pool.playing_handles() == [handles[0], handles[2], handles[3], newest], "the lowest priority is interrupted and reports finished")
	runner.assert_true(_pool.queued_handles().is_empty() and _busy_player_count() == 4, "an interrupting clip does not queue")

func _test_interrupt_equal(runner: Node) -> void:
	var handles = _play_ranked([10, 5, 5, 10])
	var newest = _play_at(5)
	runner.assert_true(_finished_handles == [handles[1]] and _pool.is_active(newest) and _pool.is_active(handles[2]), "an equal priority interrupts the first lowest voice")

func _test_refuse(runner: Node) -> void:
	var handles = _play_ranked([10, 30, 100, 50])
	var refused = _play_at(5)
	runner.assert_true(refused == TlcSoundPool.NO_HANDLE and _pool.playing_handles() == handles, "a clip below every voice is refused")
	runner.assert_true(_finished_handles.is_empty() and _pool.queued_handles().is_empty() and not _pool.is_active(refused), "a refused clip neither queues nor reports")
	_pool.players[2].finished.emit()
	runner.assert_true(_pool.is_active(_play_at(5)), "a finished voice takes any priority")

func _test_loop_survives_effect(runner: Node) -> void:
	_play_ranked([])
	_pool.voice_count = 2
	var song = _play_at(6, true)
	var first_effect = _play_at(5)
	var second_effect = _play_at(5)
	runner.assert_true(_pool.playing_handles() == [song, second_effect] and _finished_handles == [first_effect], "a loop at 6 survives an effect at 5")

func _test_position(runner: Node) -> void:
	var handle = _pool.play("long")
	runner.assert_true(_pool.position_ms(handle) >= 0 and _pool.position_ms(handle + 1) == TlcSoundPool.NO_POSITION, "only a live handle has a position")
	await _wait_for_position(runner, handle, 0)
	runner.assert_true(_pool.position_ms(handle) > 0, "the position advances")
	_pool.pause()
	var held = _pool.position_ms(handle)
	var started_paused = _pool.play("long")
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	OS.delay_msec(PAUSE_PROBE_MS)
	runner.assert_true(_pool.position_ms(handle) == held and _pool.position_ms(started_paused) == 0, "the position stands still while paused")
	_pool.resume()
	await _wait_for_position(runner, handle, held)
	runner.assert_true(_pool.position_ms(handle) > held, "the position advances again after resume")
	_pool.stop(handle)
	runner.assert_true(_pool.position_ms(handle) == TlcSoundPool.NO_POSITION, "a stopped clip has no position")

func _wait_for_position(runner: Node, handle: int, beyond: int) -> void:
	for frame_index in NATURAL_FINISH_FRAME_LIMIT:
		if _pool.position_ms(handle) > beyond:
			break
		await runner.get_tree().process_frame

func _test_host(runner: Node) -> void:
	var host = TlcGameHost.new("engine_sound_pool_test", null, null, Vector2i(640, 480))
	runner.add_child(host)
	host.pause()
	var pool = host.use_sound_pool()
	runner.assert_true(pool == host.use_sound_pool() and pool.is_paused(), "the host owns one pool, paused when the host already is")
	host.resume()
	runner.assert_true(not pool.is_paused(), "the pool resumes with the host")
	pool.register_stream("long", _clip(LONG_CLIP_BYTES))
	var handle = pool.play("long")
	host.pause()
	runner.assert_true(pool.is_paused(), "the pool pauses with the host")
	host.stop()
	runner.assert_true(not pool.is_active(handle), "stopping the host stops the pool")
	await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
	runner.remove_child(host)
	host.free()
