import collections
import os
import struct

import pytest

from pipeline.games.rrf import animations, entries, extract, sounds
from pipeline.games.rrf.sounds import AnimationTrack, CharacterTrack, SoundError
from pipeline.tlc import sound as wav_format

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")

SOUND_COUNT = 1166
SPEECH_COUNTS = {CharacterTrack: 1498, AnimationTrack: 88, type(None): 9}
TRACK_COUNTS = {CharacterTrack: 183, AnimationTrack: 1}
PART_COUNTS = {1: 12, 2: 85, 3: 616, 4: 381, 5: 485, 6: 1, 7: 45, 8: 14, 10: 42}
WAV_FORMATS = {"22050Hz_8bit_1ch": 2767}

SAMPLES = b"\x00\x7f\x80\xff\x01"


def kwav(samples=SAMPLES, count=None, magic=b"KWAV"):
    return struct.pack("<4sI", magic, len(samples) if count is None else count) + samples


def character_track(rows, reserved=0, table=None, magic=b"SNCM"):
    table = [0] * len(rows) if table is None else table
    packed = struct.pack("<4s2I", magic, reserved, len(rows)) + struct.pack(f"<{len(table)}I", *table)
    return packed + b"".join(struct.pack("<I", len(row)) + bytes(row) for row in rows)


def animation_track(frames, end=b"\xff"):
    return b"SNC\0" + bytes(frames) + end


def speech(sound, track=None, size_change=0):
    if track is None:
        return struct.pack("<2I", 8, 8 + len(sound) + size_change) + sound
    offsets = (12, 12 + len(sound), 12 + len(sound) + len(track) + size_change)
    return struct.pack("<3I", *offsets) + sound + track


ROWS = ([2, 2, 1, 255], [0, 254, 5, 255], [7, 255])


def test_wav_holds_the_samples_the_player_sends():
    wav = sounds.to_wav(sounds.decode_sound(kwav()))
    assert wav[44:49] == b"\x80\xff\x00\x7f\x81"
    assert len(wav) == 50
    info = wav_format.inspect(wav)
    assert (info["rate"], info["bits"], info["channels"], info["frame_count"]) == (22050, 8, 1, 5)
    assert struct.unpack_from("<I", wav, 4)[0] == len(wav) - 8


def test_clip_duration_comes_from_the_fixed_rate():
    assert sounds.decode_sound(kwav(bytes(2205))).duration_ms == 100


@pytest.mark.parametrize(
    "blob, message",
    [
        (b"KWAV\1", "cut off"),
        (kwav(magic=b"RIFF"), "starts with"),
        (kwav(count=4), "declares 4 samples, has 5"),
        (kwav(count=6), "declares 6 samples, has 5"),
        (kwav(b""), "no samples"),
    ],
)
def test_malformed_sounds_fail(blob, message):
    with pytest.raises(SoundError, match=message):
        sounds.decode_sound(blob)


def test_character_track_rows():
    track = sounds.decode_track(character_track(ROWS))
    assert track == CharacterTrack((2, 2, 1), ((0, 254, 5), (7,)))
    assert track.frame_count == 3
    assert [track.pose(index) for index in (-1, 0, 2, 3)] == [None, 2, 1, None]
    assert [track.part_frames(index) for index in range(4)] == [(0, 7), (None, None), (5, None), (None, None)]


def test_character_track_length_ignores_the_pose_row():
    track = sounds.decode_track(character_track([[0] * 9 + [255], [1, 1, 255]]))
    assert track.frame_count == 2


def test_animation_track_frames():
    track = sounds.decode_track(animation_track([4, 254, 2]))
    assert track == AnimationTrack((4, 254, 2))
    assert [track.frame(index) for index in (-1, 0, 1, 2, 3)] == [0, 4, 254, 2, 0]


@pytest.mark.parametrize(
    "blob, message",
    [
        (b"SNCX", "starts with"),
        (b"SNCM\0\0", "cut off"),
        (character_track(ROWS, reserved=1), "reserved 1"),
        (character_track(ROWS[:1]), "1 rows"),
        (character_track(ROWS, table=[0, 1, 0]), "not zero"),
        (character_track(ROWS)[:20], "table is cut off"),
        (character_track(ROWS)[:-1], "has 1 of 2 bytes"),
        (character_track([[1, 255], []]), "row 1 has 0 of 0"),
        (character_track([[1, 255], [1, 2]]), "no end"),
        (character_track(ROWS) + b"\0", "1 bytes left"),
        (animation_track([1], end=b""), "ends at -1"),
        (animation_track([1]) + b"\0", "ends at 5"),
    ],
)
def test_malformed_tracks_fail(blob, message):
    with pytest.raises(SoundError, match=message):
        sounds.decode_track(blob)


def test_speech_lasts_as_long_as_its_longer_half():
    short_sound = sounds.decode_speech(speech(kwav(), character_track(ROWS)))
    assert short_sound.duration_ms == 300
    long_sound = sounds.decode_speech(speech(kwav(bytes(22050)), animation_track([1, 2])))
    assert long_sound.track == AnimationTrack((1, 2))
    assert long_sound.duration_ms == 1000
    untracked = sounds.decode_speech(speech(kwav()))
    assert untracked.track is None
    assert untracked.clip.samples == SAMPLES


@pytest.mark.parametrize(
    "blob, message",
    [
        (struct.pack("<3I", 16, 0, 0), "starts at 16"),
        (struct.pack("<2I", 12, 0), "cut off"),
        (speech(kwav(), size_change=1), "declares"),
        (speech(kwav(), animation_track([1]), size_change=1), "declares"),
        (struct.pack("<3I", 12, 12, 21) + kwav(b"\0"), "track starts at 12"),
    ],
)
def test_malformed_speech_fails(blob, message):
    with pytest.raises(SoundError, match=message):
        sounds.decode_speech(blob)


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    found = collections.defaultdict(list)
    for container_name, container in extract.load(RRF_RETAIL_ROOT)["entries"].items():
        for entry in entries.decode_container(container, container_name).values():
            if entry["kind"] in sounds.DECODERS:
                found[entry["kind"]].append(sounds.DECODERS[entry["kind"]](entry["payload"]))
            elif entry["kind"] == entries.ANIMATION:
                embedded = animations.decode_animation(entry["payload"]).sounds
                found[entry["kind"]].extend(sounds.decode_sound(payload) for payload in embedded)
            elif entry["kind"] == entries.CHARACTER:
                found[entry["kind"]].append(animations.decode_character(entry["payload"]))
    return found


def test_retail_sounds(retail):
    clips = retail[entries.SOUND] + retail[entries.ANIMATION] + [item.clip for item in retail[entries.SPEECH]]
    assert len(retail[entries.SOUND]) == SOUND_COUNT
    formats = collections.Counter()
    for clip in clips:
        wav = sounds.to_wav(clip)
        info = wav_format.inspect(wav)
        formats[wav_format.format_key(info)] += 1
        assert info["frame_count"] == len(clip.samples)
        assert len(wav) == 44 + len(clip.samples) + len(clip.samples) % 2
    assert formats == WAV_FORMATS


def test_retail_tracks(retail):
    spoken = [item.track for item in retail[entries.SPEECH]]
    assert collections.Counter(map(type, spoken)) == SPEECH_COUNTS
    assert collections.Counter(map(type, retail[entries.TRACK])) == TRACK_COUNTS
    tracks = [track for track in spoken + retail[entries.TRACK] if isinstance(track, CharacterTrack)]
    assert collections.Counter(len(track.parts) for track in tracks) == PART_COUNTS
    shapes = [(len(character.parts), len(character.poses)) for character in retail[entries.CHARACTER]]
    for track in tracks:
        assert any(len(track.parts) <= parts and max(track.poses) < poses for parts, poses in shapes)
