class_name TlcSoundStream
extends RefCounted

const EXTENSION = ".ogg"

static func from_bytes(sound_bytes: PackedByteArray) -> AudioStreamOggVorbis:
	if sound_bytes.is_empty():
		return null
	return AudioStreamOggVorbis.load_from_buffer(sound_bytes)

static func sample_rate(stream: AudioStreamOggVorbis) -> int:
	return int(stream.packet_sequence.sampling_rate) if stream.packet_sequence != null else 0

static func frame_count(stream: AudioStreamOggVorbis) -> int:
	return roundi(stream.get_length() * sample_rate(stream))

static func looped_copy(stream: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	var copy: AudioStreamOggVorbis = stream.duplicate()
	copy.loop = true
	copy.loop_offset = 0.0
	return copy

static func without_loop(stream: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	if not stream.loop:
		return stream
	var single_pass: AudioStreamOggVorbis = stream.duplicate()
	single_pass.loop = false
	return single_pass

static func description(stream: AudioStreamOggVorbis) -> String:
	return str(sample_rate(stream)) + " Hz  " + str(snappedf(stream.get_length(), 0.001)) + " s  " + str(frame_count(stream)) + " frames"
