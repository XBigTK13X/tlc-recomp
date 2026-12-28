class_name TlcSoundStream
extends RefCounted

const VORBIS_EXTENSION = ".ogg"
const WAVE_EXTENSION = ".wav"
const EXTENSIONS = [VORBIS_EXTENSION, WAVE_EXTENSION]
const RIFF_ALIGNMENT = 2
const RIFF_SIZE_OFFSET = 4
const RIFF_HEADER_SIZE = 8

static func from_bytes(sound_bytes: PackedByteArray, extension: String) -> AudioStream:
	if sound_bytes.is_empty():
		return null
	if extension == VORBIS_EXTENSION:
		return AudioStreamOggVorbis.load_from_buffer(sound_bytes)
	return AudioStreamWAV.load_from_buffer(padded_riff(sound_bytes))

static func padded_riff(wave_bytes: PackedByteArray) -> PackedByteArray:
	if wave_bytes.size() % RIFF_ALIGNMENT == 0 or wave_bytes.size() < RIFF_HEADER_SIZE:
		return wave_bytes
	var padded = wave_bytes.duplicate()
	padded.append(0)
	padded.encode_u32(RIFF_SIZE_OFFSET, padded.size() - RIFF_HEADER_SIZE)
	return padded

static func sample_rate(stream: AudioStream) -> int:
	if stream is AudioStreamOggVorbis:
		return int(stream.packet_sequence.sampling_rate) if stream.packet_sequence != null else 0
	return stream.mix_rate

static func frame_count(stream: AudioStream) -> int:
	return roundi(stream.get_length() * sample_rate(stream))

static func is_looping(stream: AudioStream) -> bool:
	if stream is AudioStreamOggVorbis:
		return stream.loop
	return stream.loop_mode != AudioStreamWAV.LOOP_DISABLED

static func looped_copy(stream: AudioStream) -> AudioStream:
	var copy: AudioStream = stream.duplicate()
	if stream is AudioStreamOggVorbis:
		copy.loop = true
		copy.loop_offset = 0.0
		return copy
	var bytes_per_frame = 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
	if stream.stereo:
		bytes_per_frame *= 2
	copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	copy.loop_begin = 0
	copy.loop_end = stream.data.size() / bytes_per_frame
	return copy

static func without_loop(stream: AudioStream) -> AudioStream:
	if not is_looping(stream):
		return stream
	var single_pass: AudioStream = stream.duplicate()
	if stream is AudioStreamOggVorbis:
		single_pass.loop = false
	else:
		single_pass.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return single_pass

static func description(stream: AudioStream) -> String:
	var codec = "Vorbis" if stream is AudioStreamOggVorbis else "WAV"
	return codec + "  " + str(sample_rate(stream)) + " Hz  " + str(snappedf(stream.get_length(), 0.001)) + " s  " + str(frame_count(stream)) + " frames"
