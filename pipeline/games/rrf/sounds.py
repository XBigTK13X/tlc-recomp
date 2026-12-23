import dataclasses
import struct

from pipeline.games.rrf import entries

SAMPLE_RATE = 22050
CHANNEL_COUNT = 1
SAMPLE_BITS = 8
PCM_FORMAT = 1
SIGN_FLIP = bytes(sample ^ 0x80 for sample in range(256))
RIFF_HEADER = struct.Struct("<4sI4s")
FORMAT_CHUNK = struct.Struct("<4sIHHIIHH")
FORMAT_SIZE = 16
CHUNK_HEADER = struct.Struct("<4sI")

SOUND_MAGIC = b"KWAV"
SOUND_HEADER = struct.Struct("<4sI")
DWORD = struct.Struct("<I")

CHARACTER_TRACK_MAGIC = b"SNCM"
CHARACTER_TRACK_HEADER = struct.Struct("<4s2I")
ANIMATION_TRACK_MAGIC = b"SNC\0"
TRACK_END = 0xFF
HIDDEN_FRAMES = (0xFE, 0xFF)
FRAME_MILLISECONDS = 100


class SoundError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class Clip:
    samples: bytes

    @property
    def duration_ms(self):
        return len(self.samples) * 1000 / SAMPLE_RATE


@dataclasses.dataclass(frozen=True)
class CharacterTrack:
    poses: tuple
    parts: tuple

    @property
    def frame_count(self):
        return max((len(part) for part in self.parts), default=0)

    def pose(self, frame_index):
        return shown_frame(self.poses, frame_index)

    def part_frames(self, frame_index):
        return tuple(shown_frame(part, frame_index) for part in self.parts)


@dataclasses.dataclass(frozen=True)
class AnimationTrack:
    frames: tuple

    @property
    def frame_count(self):
        return len(self.frames)

    def frame(self, frame_index):
        return self.frames[frame_index] if 0 <= frame_index < len(self.frames) else 0


@dataclasses.dataclass(frozen=True)
class Speech:
    clip: Clip
    track: CharacterTrack | AnimationTrack | None

    @property
    def duration_ms(self):
        track_ms = 0 if self.track is None else self.track.frame_count * FRAME_MILLISECONDS
        return max(self.clip.duration_ms, track_ms)


def shown_frame(values, frame_index):
    if not 0 <= frame_index < len(values) or values[frame_index] in HIDDEN_FRAMES:
        return None
    return values[frame_index]


def take(payload, layout, cursor, label):
    if cursor + layout.size > len(payload):
        raise SoundError(f"{label} is cut off")
    return layout.unpack_from(payload, cursor)


def decode_sound(payload):
    magic, sample_count = take(payload, SOUND_HEADER, 0, "sound header")
    if magic != SOUND_MAGIC:
        raise SoundError(f"sound starts with {magic!r}")
    samples = payload[SOUND_HEADER.size :]
    if not sample_count:
        raise SoundError("sound has no samples")
    if sample_count != len(samples):
        raise SoundError(f"sound declares {sample_count} samples, has {len(samples)}")
    return Clip(bytes(samples))


def decode_character_track(payload):
    _, reserved, value_count = take(payload, CHARACTER_TRACK_HEADER, 0, "track header")
    if reserved or value_count < 2:
        raise SoundError(f"character track has {value_count} rows, reserved {reserved}")
    cursor = CHARACTER_TRACK_HEADER.size + DWORD.size * value_count
    if cursor > len(payload):
        raise SoundError("track table is cut off")
    if any(payload[CHARACTER_TRACK_HEADER.size : cursor]):
        raise SoundError("track table is not zero")
    rows = []
    for row_index in range(value_count):
        (row_size,) = take(payload, DWORD, cursor, f"row {row_index}")
        cursor += DWORD.size
        row = payload[cursor : cursor + row_size]
        if not row_size or len(row) != row_size:
            raise SoundError(f"row {row_index} has {len(row)} of {row_size} bytes")
        if row[-1] != TRACK_END:
            raise SoundError(f"row {row_index} has no end")
        rows.append(tuple(row[:-1]))
        cursor += row_size
    if cursor != len(payload):
        raise SoundError(f"track has {len(payload) - cursor} bytes left")
    return CharacterTrack(rows[0], tuple(rows[1:]))


def decode_animation_track(payload):
    end = payload.find(TRACK_END, len(ANIMATION_TRACK_MAGIC))
    if end != len(payload) - 1:
        raise SoundError(f"animation track of {len(payload)} bytes ends at {end}")
    return AnimationTrack(tuple(payload[len(ANIMATION_TRACK_MAGIC) : end]))


def decode_track(payload):
    magic = payload[:4]
    if magic == CHARACTER_TRACK_MAGIC:
        return decode_character_track(payload)
    if magic == ANIMATION_TRACK_MAGIC:
        return decode_animation_track(payload)
    raise SoundError(f"track starts with {magic!r}")


def decode_speech(payload):
    (sound_offset,) = take(payload, DWORD, 0, "speech header")
    if sound_offset not in (entries.SPEECH_WITHOUT_TRACK, entries.SPEECH_WITH_TRACK):
        raise SoundError(f"speech sound starts at {sound_offset}")
    offsets = take(payload, struct.Struct(f"<{sound_offset // DWORD.size}I"), 0, "speech header")
    if offsets[-1] != len(payload):
        raise SoundError(f"speech declares {offsets[-1]} bytes, has {len(payload)}")
    if sound_offset == entries.SPEECH_WITHOUT_TRACK:
        return Speech(decode_sound(payload[sound_offset:]), None)
    track_offset = offsets[1]
    if not sound_offset < track_offset < len(payload):
        raise SoundError(f"speech track starts at {track_offset}")
    return Speech(decode_sound(payload[sound_offset:track_offset]), decode_track(payload[track_offset:]))


DECODERS = {
    entries.SOUND: decode_sound,
    entries.SPEECH: decode_speech,
    entries.TRACK: decode_track,
}


def to_wav(clip):
    block_align = CHANNEL_COUNT * SAMPLE_BITS // 8
    data_size = len(clip.samples)
    body = FORMAT_CHUNK.pack(
        b"fmt ",
        FORMAT_SIZE,
        PCM_FORMAT,
        CHANNEL_COUNT,
        SAMPLE_RATE,
        SAMPLE_RATE * block_align,
        block_align,
        SAMPLE_BITS,
    )
    body += CHUNK_HEADER.pack(b"data", data_size) + clip.samples.translate(SIGN_FLIP) + bytes(data_size & 1)
    return RIFF_HEADER.pack(b"RIFF", len(body) + 4, b"WAVE") + body
