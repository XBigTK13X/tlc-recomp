import collections
import os
import struct

import pytest

from pipeline.games.rrk import extract, sounds
from pipeline.games.rrk.sounds import SoundFormatError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
CLIP_COUNT = 2233
WAV_RATE_COUNTS = {22050: 2034, 22255: 180, 22254: 7, 22000: 5, 11025: 4, 18000: 1, 8000: 1, 11127: 1}
PLAYBACK_RATE_COUNTS = {22050: 1821, 22255: 404, 11025: 4, 11127: 1, 18000: 1, 8000: 1}
UNPLAYABLE_FREQUENCY_COUNT = 2


def chunk(identifier, body, pad=False):
    data = identifier + struct.pack("<I", len(body)) + body
    return data + (b"\x00" if pad else b"")


def format_body(rate=22050, channels=1, bits=8, tag=1, extra=b""):
    block_align = channels * bits // 8
    return struct.pack("<HHIIHH", tag, channels, rate, rate * block_align, block_align, bits) + extra


def make_wav(chunks, riff_size=None):
    body = b"WAVE" + b"".join(chunks)
    return b"RIFF" + struct.pack("<I", len(body) if riff_size is None else riff_size) + body


def make_descriptor(pan=0, frequency=22050, volume=0, kind=2):
    return struct.pack("<IIiii", 0x10001, kind, pan, frequency, volume)


PCM = bytes(range(10))


def simple(rate=22050, pcm=PCM, **kwargs):
    return make_wav([chunk(b"fmt ", format_body(rate)), chunk(b"data", pcm, pad=len(pcm) & 1 == 1)], **kwargs)


def test_plain_clip_keeps_its_own_rate_and_pcm():
    clip = sounds.parse_wav(simple(rate=11025))
    assert (clip.channels, clip.wav_rate, clip.bits, clip.pcm) == (1, 11025, 8, PCM)
    assert clip.playback_rate == 11025
    assert clip.duration_ms == len(PCM) * 1000 // 11025


def test_riff_size_field_is_ignored():
    clip = sounds.parse_wav(simple(riff_size=5))
    assert clip.pcm == PCM
    assert not clip.riff_size_matches()


def test_extra_chunks_before_and_after_data_are_skipped():
    blob = make_wav(
        [chunk(b"fmt ", format_body()), chunk(b"fact", b"\x01\x00\x00\x00"), chunk(b"data", PCM), chunk(b"LIST", b"abcd")]
    )
    assert sounds.parse_wav(blob).pcm == PCM


def test_format_chunk_of_eighteen_bytes_is_pcm():
    blob = make_wav([chunk(b"fmt ", format_body(extra=b"\x00\x00")), chunk(b"data", PCM)])
    assert sounds.parse_wav(blob).wav_rate == 22050


def test_odd_data_chunk_pad_byte_is_not_skipped_by_the_reader():
    odd = bytes(range(9))
    blob = make_wav([chunk(b"fmt ", format_body()), chunk(b"data", odd, pad=True)])
    clip = sounds.parse_wav(blob)
    assert clip.pcm == odd
    assert clip.trailing == 1


def test_garbage_after_odd_data_chunk_stops_the_walk_without_error():
    odd = bytes(range(9))
    junk = b"\x00LIST" + struct.pack("<I", 17492) + bytes(60)
    blob = make_wav([chunk(b"fmt ", format_body()), chunk(b"data", odd), junk])
    clip = sounds.parse_wav(blob)
    assert clip.pcm == odd


def test_format_after_data_is_accepted():
    blob = make_wav([chunk(b"data", PCM), chunk(b"fmt ", format_body(rate=8000))])
    assert sounds.parse_wav(blob).wav_rate == 8000


@pytest.mark.parametrize(
    "blob",
    [
        b"RIFF",
        simple()[:4] + simple()[4:8] + b"AVI " + simple()[12:],
        make_wav([chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body())]),
        make_wav([chunk(b"fmt ", format_body()[:12]), chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body()[:14]), chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body(tag=2, extra=b"\x00\x00")), chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body()), chunk(b"fmt ", format_body()), chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body()), chunk(b"data", PCM), chunk(b"data", PCM)]),
        make_wav([chunk(b"fmt ", format_body()), b"data" + struct.pack("<I", 99) + PCM]),
    ],
)
def test_malformed_wav_is_rejected(blob):
    with pytest.raises(SoundFormatError):
        sounds.parse_wav(blob)


def test_descriptor_frequency_overrides_the_wav_rate():
    clip = sounds.parse_wav(simple(rate=22050), make_descriptor(frequency=22255))
    assert clip.wav_rate == 22050
    assert clip.playback_rate == 22255


def test_descriptor_values_outside_the_setter_ranges_are_ignored():
    clip = sounds.parse_wav(simple(rate=22050), make_descriptor(pan=7338874, frequency=7337512, volume=1598455730))
    assert (clip.playback_rate, clip.pan, clip.volume) == (22050, 0, 0)
    zero = sounds.parse_wav(simple(rate=11025), make_descriptor(frequency=0))
    assert zero.playback_rate == 11025


def test_descriptor_volume_and_pan_are_kept_when_accepted():
    clip = sounds.parse_wav(simple(), make_descriptor(pan=-500, volume=-236))
    assert (clip.pan, clip.volume) == (-500, -236)
    edge = sounds.parse_wav(simple(), make_descriptor(volume=-10000, frequency=100))
    assert edge.volume == 0
    assert edge.playback_rate == 100


def test_missing_descriptor_is_allowed_and_bad_ones_are_not():
    assert sounds.parse_wav(simple(), None).playback_rate == 22050
    with pytest.raises(SoundFormatError):
        sounds.parse_wav(simple(), make_descriptor()[:-1])
    with pytest.raises(SoundFormatError):
        sounds.parse_wav(simple(), make_descriptor(kind=1))


def test_to_wav_round_trips_with_the_playback_rate():
    clip = sounds.parse_wav(simple(rate=22050), make_descriptor(frequency=22255))
    again = sounds.parse_wav(sounds.to_wav(clip))
    assert again.pcm == PCM
    assert again.wav_rate == 22255
    assert again.riff_size_matches()


def test_lip_sync_and_midi_evidence_is_found_when_present():
    entry = {
        "storage": "LipSync/Mouth",
        "payload_stream": "LipSync/Mouth/Mouth.mpf",
        "payload": b"[Energy Vals]",
        "descriptor": None,
    }
    loaded = {"libraries": {"Lib": {"resources": {("SND", 1): entry}}}}
    kinds = {item[2] for item in sounds.lip_sync_evidence(loaded)}
    assert kinds == {"root", "stream", "marker"}
    midi = dict(entry, storage="Sound/Tune", payload_stream="Sound/Tune/Tune.mid", payload=b"MThd")
    loaded = {"libraries": {"Lib": {"resources": {("SND", 1): midi}}}}
    assert sounds.midi_evidence(loaded) == [("Lib", "Sound/Tune")]


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    loaded = extract.load(RRK_RETAIL_ROOT)
    return loaded, sounds.decode_all(loaded)


def test_retail_clip_count_and_wav_rates(retail):
    _, clips = retail
    assert len(clips) == CLIP_COUNT
    assert dict(collections.Counter(clip.wav_rate for clip in clips.values())) == WAV_RATE_COUNTS
    assert all(clip.channels == 1 and clip.bits == 8 for clip in clips.values())


def test_retail_playback_rates_follow_the_descriptors(retail):
    _, clips = retail
    counts = collections.Counter(clip.playback_rate for clip in clips.values() if clip.descriptor is not None)
    assert dict(counts) == PLAYBACK_RATE_COUNTS
    unplayable = [clip for clip in clips.values() if clip.descriptor and not clip.descriptor.frequency_accepted()]
    assert len(unplayable) == UNPLAYABLE_FREQUENCY_COUNT
    assert sum(1 for clip in clips.values() if clip.descriptor is None) == 1


def test_retail_riff_size_field_is_unreliable_and_pad_bytes_are_unread(retail):
    _, clips = retail
    assert sum(1 for clip in clips.values() if not clip.riff_size_matches()) == 585
    assert all(clip.duration_ms > 0 for clip in clips.values())


def test_retail_has_no_lip_sync_data_and_no_midi(retail):
    loaded, _ = retail
    assert sounds.lip_sync_evidence(loaded) == []
    assert sounds.midi_evidence(loaded) == []
