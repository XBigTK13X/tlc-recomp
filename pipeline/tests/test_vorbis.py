import math
import struct
import subprocess

import pytest

from pipeline import build_config, build_portal
from pipeline.tlc import vorbis

QUALITY = 3
LONG_FRAMES = 4096
PAGED_FRAMES = 66151


def tone(bits, rate, frames):
    values = [math.sin(2 * math.pi * 440 * ii / rate) * 0.5 for ii in range(frames)]
    if bits == 8:
        pcm = bytes(round(128 + value * 127) for value in values)
    else:
        pcm = struct.pack(f"<{frames}h", *(round(value * 32767) for value in values))
    return {"channels": 1, "rate": rate, "bits": bits, "pcm": pcm}


def header_rate(data):
    return struct.unpack_from("<I", data, data.index(b"\x01vorbis") + 12)[0]


def end_position(data):
    return struct.unpack_from("<q", data, data.rindex(b"OggS") + 6)[0]


def decoded_frames(data):
    command = ["ffmpeg", "-v", "error", "-i", "pipe:0", "-f", "s16le", "pipe:1"]
    return len(subprocess.run(command, input=data, capture_output=True, check=True).stdout) // 2


@pytest.mark.parametrize("bits", [8, 16])
@pytest.mark.parametrize("rate", [11025, 22050])
def test_tone_keeps_its_length_and_encodes_identically(bits, rate):
    clip = tone(bits, rate, PAGED_FRAMES)
    data = vorbis.encode(clip, rate, QUALITY)
    assert data.startswith(b"OggS")
    assert data == vorbis.encode(clip, rate, QUALITY)
    assert header_rate(data) == rate
    assert end_position(data) == PAGED_FRAMES
    assert decoded_frames(data) == PAGED_FRAMES


@pytest.mark.parametrize("clip", [
    {"channels": 1, "rate": 22050, "bits": 8, "pcm": b"\xc0"},
    {"channels": 1, "rate": 22050, "bits": 16, "pcm": bytes(2 * LONG_FRAMES)},
])
def test_one_sample_and_silent_clips_keep_their_length(clip):
    data = vorbis.encode(clip, clip["rate"], QUALITY)
    assert data.startswith(b"OggS")
    assert data == vorbis.encode(clip, clip["rate"], QUALITY)
    assert end_position(data) == len(clip["pcm"]) // (clip["bits"] // 8)


def test_header_carries_the_playback_rate_without_resampling():
    data = vorbis.encode(tone(8, 22050, LONG_FRAMES), 11000, QUALITY)
    assert header_rate(data) == 11000
    assert end_position(data) == LONG_FRAMES


def test_missing_encoder_stops_the_build_before_extraction(tmp_path, monkeypatch):
    monkeypatch.setattr(vorbis.shutil, "which", lambda name: None)
    monkeypatch.setattr(build_portal, "skip_reason", lambda *arguments: "")
    entries = [build_config.BuildEntry("alpha", "Alpha", True, "/retail")]
    extracted = []
    monkeypatch.setattr(build_portal, "build_one", lambda *arguments: extracted.append(arguments))
    with pytest.raises(vorbis.VorbisError, match="ffmpeg is not installed"):
        build_portal.build(entries, str(tmp_path), str(tmp_path), lambda game_id: None)
    assert extracted == []
