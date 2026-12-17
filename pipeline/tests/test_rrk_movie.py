import os
import shutil
import struct

import pytest

from pipeline.games.rrk import movie
from pipeline.games.rrk.movie import MovieError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
MOVIE_PATH = os.path.join(RRK_RETAIL_ROOT, "TYPHOON", "surf.smk")
SCRATCH = os.path.join(REPO_ROOT, "work", "scratch", "rrk")
FRAME_COUNT = 68
FRAME_MILLISECONDS = 125.0
AUDIO_RATE = 22050


def synthetic_header(frames=3, rate=100, flags=0, audio_word=0x40000000 | 0x80000000 | 11025, types=(1, 0, 0)):
    head = struct.pack("<4sIIIiI", b"SMK2", 64, 48, frames, rate, flags)
    head += struct.pack("<7I", *([10] + [0] * 6))
    head += struct.pack("<5I", 1, 1, 1, 1, 1)
    head += struct.pack("<7I", *([audio_word] + [0] * 6))
    head += struct.pack("<I", 0)
    stored = frames + (1 if flags & 1 else 0)
    head += struct.pack(f"<{stored}I", *([100] * stored))
    return head + bytes(types[:stored])


def test_synthetic_header_fields():
    header = movie.parse_header(synthetic_header())
    assert (header["width"], header["height"], header["frames"]) == (64, 48, 3)
    assert header["frame_milliseconds"] == 100.0
    assert header["palette_frames"] == 1
    assert header["audio_tracks"] == [{"slot": 0, "rate": 11025, "compressed": True, "bits": 8, "channels": 1}]
    assert header["duration"] == pytest.approx(0.3)


def test_negative_rate_is_hundredths_of_a_millisecond():
    assert movie.frame_milliseconds(-10000) == 100.0
    assert movie.frame_milliseconds(0) == 100.0
    assert movie.frame_milliseconds(125) == 125.0


def test_ring_frame_adds_a_stored_entry():
    header = movie.parse_header(synthetic_header(flags=1, types=(1, 1, 0, 0)))
    assert header["ring_frame"] is True
    assert header["palette_frames"] == 2


def test_not_a_smacker_file_is_rejected():
    with pytest.raises(MovieError):
        movie.parse_header(b"RIFF" + bytes(100))


def test_cut_off_type_table_is_rejected():
    with pytest.raises(MovieError):
        movie.parse_header(synthetic_header()[:-2])


def test_missing_ffmpeg_raises_clear_error(monkeypatch):
    monkeypatch.setattr(shutil, "which", lambda name: None)
    with pytest.raises(MovieError, match="missing required tool"):
        movie.require_tools()


def test_missing_encoder_raises_clear_error(monkeypatch):
    class Result:
        stdout = " V....D libx264 H.264\n"
        returncode = 0

    monkeypatch.setattr(shutil, "which", lambda name: "/bin/" + name)
    monkeypatch.setattr(movie.subprocess, "run", lambda *args, **kwargs: Result())
    with pytest.raises(MovieError, match="libtheora"):
        movie.require_tools()


def retail_ready():
    if not os.path.isfile(MOVIE_PATH):
        pytest.skip("RRK retail files are not present")
    try:
        movie.require_tools()
    except MovieError:
        pytest.skip("ffmpeg with libtheora and libvorbis is not available")


def test_retail_header():
    retail_ready()
    with open(MOVIE_PATH, "rb") as handle:
        header = movie.parse_header(handle.read())
    assert (header["width"], header["height"]) == (640, 480)
    assert header["frames"] == FRAME_COUNT
    assert header["frame_milliseconds"] == FRAME_MILLISECONDS
    assert header["palette_frames"] == 1
    assert [track["rate"] for track in header["audio_tracks"]] == [AUDIO_RATE]


def test_retail_decodes_without_errors():
    retail_ready()
    movie.verify_decode(MOVIE_PATH)


def test_retail_transcode_matches_duration_and_streams():
    retail_ready()
    with open(MOVIE_PATH, "rb") as handle:
        header = movie.parse_header(handle.read())
    output = os.path.join(SCRATCH, "test_surf.ogv")
    movie.transcode(MOVIE_PATH, output, header)
    streams = movie.probe(output)
    assert sorted(stream["codec_type"] for stream in streams) == ["audio", "video"]
    video = next(stream for stream in streams if stream["codec_type"] == "video")
    assert (video["width"], video["height"]) == (640, 480)
    assert abs(float(video["duration"]) - header["duration"]) <= header["frame_milliseconds"] / 1000.0
    os.remove(output)
