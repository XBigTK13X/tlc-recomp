extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")

const LONG_CLIP_BYTES = 22050 * 5
const SHORT_CLIP_BYTES = 1000
const ODD_MIX_RATE = 22254
const LOW_MIX_RATE = 11025
const TINY_CLIP_BYTES = 100
const NATURAL_FINISH_FRAME_LIMIT = 600
const AUDIO_CLEANUP_FRAMES = 5

var _channel: TlcSoundChannel
var _finished_keys: Array = []

func run(runner: Node) -> void:
	for test_name in [
		"_test_plays_when_idle", "_test_drop", "_test_interrupt", "_test_mute_completes_immediately",
		"_test_finished_order", "_test_short_clip", "_test_output_rate", "_test_native_rate_and_format",
		"_test_tiny_clip_plays", "_test_empty_clip", "_test_vorbis", "_test_stop",
		"_test_say_awaits_completion", "_test_say_cancel", "_test_say_muted_and_dropped",
	]:
		_channel = TlcSoundChannel.new()
		runner.add_child(_channel)
		_finished_keys.clear()
		_channel.finished.connect(func(key): _finished_keys.append(key))
		for key in ["low", "high", "other", "speech"]:
			_channel.register_stream(key, _clip(LONG_CLIP_BYTES, TlcSoundChannel.OUTPUT_MIX_RATE))
		_channel.register_stream("short", _clip(SHORT_CLIP_BYTES, TlcSoundChannel.OUTPUT_MIX_RATE))
		_channel.register_stream("odd", _clip(LONG_CLIP_BYTES, ODD_MIX_RATE))
		await call(test_name, runner)
		_channel.stop()
		await EngineTestSupport.wait_frames(runner, AUDIO_CLEANUP_FRAMES)
		runner.remove_child(_channel)
		_channel.free()

static func _clip(byte_count: int, mix_rate: int) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	var data = PackedByteArray()
	data.resize(byte_count)
	stream.data = data
	return stream

func _test_plays_when_idle(runner: Node) -> void:
	var started = _channel.play("low", 1)
	runner.assert_true(started and _channel.is_playing() and _channel.current_key() == "low" and _channel.current_priority() == 1, "an idle channel plays any request")
	_channel.notify_playback_finished()
	runner.assert_true(not _channel.is_playing() and _channel.current_key() == "" and _finished_keys == ["low"], "natural completion emits finished and leaves the channel idle")
	runner.assert_true(_channel.play("other", 0), "an idle channel ignores the priority of the finished sound")

func _test_drop(runner: Node) -> void:
	_channel.play("high", 5)
	var lower = _channel.play("low", 4)
	var equal = _channel.play("other", 5)
	runner.assert_true(not lower and not equal and _channel.current_key() == "high" and _finished_keys.is_empty(), "lower and equal priority requests are dropped and return false")

func _test_interrupt(runner: Node) -> void:
	_channel.play("low", 1)
	var started = _channel.play("high", 2)
	runner.assert_true(started and _channel.current_key() == "high" and _channel.current_priority() == 2, "a higher priority request cuts the current sound")
	runner.assert_true(_finished_keys == ["low"], "the cut sound reports finished")

func _test_mute_completes_immediately(runner: Node) -> void:
	_channel.set_category_muted(TlcSoundChannel.Category.SPEECH, true)
	_channel.play("low", 1, TlcSoundChannel.Category.EFFECT)
	var muted = _channel.play("speech", 9, TlcSoundChannel.Category.SPEECH)
	runner.assert_true(muted and _finished_keys == ["speech"] and _channel.current_key() == "low", "a muted request returns true, finishes at once, and leaves the current sound alone")
	_channel.notify_playback_finished()
	_channel.set_category_muted(TlcSoundChannel.Category.EFFECT, true)
	_channel.set_category_muted(TlcSoundChannel.Category.SPEECH, false)
	runner.assert_true(_channel.play("other", 1, TlcSoundChannel.Category.EFFECT) and not _channel.is_playing(), "effects mute independently of speech")
	runner.assert_true(_channel.play("speech", 1, TlcSoundChannel.Category.SPEECH) and _channel.current_key() == "speech", "unmuted speech still plays")

func _test_finished_order(runner: Node) -> void:
	_channel.play("low", 1)
	_channel.play("high", 3)
	_channel.play("other", 2)
	_channel.notify_playback_finished()
	_channel.play("other", 2)
	_channel.stop()
	runner.assert_true(_finished_keys == ["low", "high", "other"], "finished fires in order: cut sound, completed sound, stopped sound")

func _test_short_clip(runner: Node) -> void:
	_channel.play("low", 1)
	var started = _channel.play("short", 2)
	runner.assert_true(started and _finished_keys == ["low", "short"] and not _channel.is_playing(), "a clip under 2048 bytes cuts the current sound and completes at once")

func _test_output_rate(runner: Node) -> void:
	_channel.play("odd", 1)
	var output: AudioStreamWAV = _channel.player.stream
	runner.assert_true(output.mix_rate == TlcSoundChannel.OUTPUT_MIX_RATE, "every clip plays at the 22050 Hz device rate")
	runner.assert_true(output.data.size() == LONG_CLIP_BYTES, "the 22050 Hz copy keeps the original samples")

static func _wave_clip(byte_count: int, mix_rate: int, sample_bits: int) -> AudioStreamWAV:
	var block_bytes = int(sample_bits / 8.0)
	var header = StreamPeerBuffer.new()
	header.put_data("RIFF".to_ascii_buffer())
	header.put_u32(36 + byte_count)
	header.put_data("WAVEfmt ".to_ascii_buffer())
	header.put_u32(16)
	header.put_u16(1)
	header.put_u16(1)
	header.put_u32(mix_rate)
	header.put_u32(mix_rate * block_bytes)
	header.put_u16(block_bytes)
	header.put_u16(sample_bits)
	header.put_data("data".to_ascii_buffer())
	header.put_u32(byte_count)
	var samples = PackedByteArray()
	samples.resize(byte_count)
	header.put_data(samples)
	return AudioStreamWAV.load_from_buffer(header.data_array)

func _test_native_rate_and_format(runner: Node) -> void:
	_channel.output_mix_rate = 0
	var clips = {
		"low_rate": [LOW_MIX_RATE, 8, AudioStreamWAV.FORMAT_8_BITS],
		"wide": [TlcSoundChannel.OUTPUT_MIX_RATE, 16, AudioStreamWAV.FORMAT_16_BITS],
	}
	for key in clips:
		var expected: Array = clips[key]
		_channel.register_stream(key, _wave_clip(LONG_CLIP_BYTES, expected[0], expected[1]))
		_channel.stop()
		_channel.play(key, 1)
		var output: AudioStreamWAV = _channel.player.stream
		runner.assert_true(output.mix_rate == expected[0] and output.format == expected[2] and output.data.size() == LONG_CLIP_BYTES, "a channel without a rate override keeps the rate and format of " + key)

func _test_tiny_clip_plays(runner: Node) -> void:
	_channel.short_clip_frames = 0
	_channel.register_stream("tiny", _clip(TINY_CLIP_BYTES, LOW_MIX_RATE))
	var started = _channel.play("tiny", 1)
	runner.assert_true(started and _channel.current_key() == "tiny" and _finished_keys.is_empty(), "a channel without a short clip limit plays a 100 byte clip")
	for frame_index in NATURAL_FINISH_FRAME_LIMIT:
		if not _channel.is_playing():
			break
		await runner.get_tree().process_frame
	runner.assert_true(_finished_keys == ["tiny"] and not _channel.is_playing(), "the 100 byte clip finishes")

func _test_empty_clip(runner: Node) -> void:
	_channel.short_clip_frames = 0
	_channel.register_stream("empty", _clip(0, LOW_MIX_RATE))
	var started = _channel.play("empty", 1)
	runner.assert_true(started and _finished_keys == ["empty"] and not _channel.is_playing(), "an empty clip completes at once on any channel")

func _test_vorbis(runner: Node) -> void:
	var pack = EngineTestSupport.fixture_pack()
	_channel.pack = pack
	_channel.play(EngineTestSupport.FIXTURE_TONE_2047_FRAMES, 1)
	runner.assert_true(_finished_keys == [EngineTestSupport.FIXTURE_TONE_2047_FRAMES] and not _channel.is_playing(), "a Vorbis clip of 2047 frames completes at once")
	_finished_keys.clear()
	_channel.play(EngineTestSupport.FIXTURE_TONE_2048_FRAMES, 1)
	runner.assert_true(_channel.is_playing() and _channel.player.stream is AudioStreamOggVorbis, "a Vorbis clip of 2048 frames plays")
	for frame_index in NATURAL_FINISH_FRAME_LIMIT:
		if not _channel.is_playing():
			break
		await runner.get_tree().process_frame
	runner.assert_true(_finished_keys == [EngineTestSupport.FIXTURE_TONE_2048_FRAMES], "a Vorbis clip finishes")
	_channel.pack = null
	pack.close()

func _test_stop(runner: Node) -> void:
	_channel.play("low", 7)
	_channel.stop()
	runner.assert_true(not _channel.is_playing() and _finished_keys == ["low"] and _channel.player.stream == null, "stop silences the channel and emits finished")
	_channel.stop()
	runner.assert_true(_finished_keys == ["low"], "stop on an idle channel emits nothing")

func _test_say_awaits_completion(runner: Node) -> void:
	var clock = TlcClock.new()
	var sequence = TlcSequence.create(clock, _channel)
	var results: Array = []
	var speak = func():
		results.append(await sequence.say("speech", 3))
		results.append("after")
	speak.call()
	runner.assert_true(results.is_empty() and sequence.pending_step_count() == 1, "say waits while its sound plays")
	_channel.play("low", 1)
	runner.assert_true(results.is_empty(), "a dropped request does not complete someone else's say")
	_channel.notify_playback_finished()
	runner.assert_true(results.is_empty(), "say resumes on a tick, not inside the sound callback")
	clock.step_ticks(1)
	runner.assert_true(results == [true, "after"] and sequence.pending_step_count() == 0, "say resumes on the first tick after its sound finishes")
	sequence.clock.free()

func _test_say_cancel(runner: Node) -> void:
	var sequence = TlcSequence.create(TlcClock.new(), _channel)
	var results: Array = []
	var speak = func():
		results.append(await sequence.say("speech", 3))
		results.append(await sequence.say("other", 9))
	speak.call()
	sequence.cancel()
	runner.assert_true(results == [false, false] and sequence.is_cancelled(), "cancel resumes a pending say with false and later steps return false")
	runner.assert_true(_channel.current_key() == "speech", "steps after cancel do not start sounds")
	sequence.clock.free()

func _test_say_muted_and_dropped(runner: Node) -> void:
	var sequence = TlcSequence.create(TlcClock.new(), _channel)
	_channel.set_category_muted(TlcSoundChannel.Category.SPEECH, true)
	var muted_result = await sequence.say("speech", 3)
	_channel.set_category_muted(TlcSoundChannel.Category.SPEECH, false)
	_channel.play("high", 9)
	var dropped_result = await sequence.say("speech", 3)
	runner.assert_true(muted_result and dropped_result and sequence.pending_step_count() == 0, "muted and dropped say requests complete immediately")
	sequence.clock.free()
