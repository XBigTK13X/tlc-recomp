import os

import pytest

from pipeline.tlc import movie

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHORT_MOVIE = os.path.join(REPO_ROOT, "airef", "games", "rrs", "DATA", "COMETS.SMK")
SCRATCH = os.path.join(REPO_ROOT, "work", "scratch", "rrs")


def test_retail_transcode_matches_streams_and_duration():
    if not os.path.isfile(SHORT_MOVIE):
        pytest.skip("RRS retail files are not present")
    try:
        movie.require_tools()
    except movie.MovieError:
        pytest.skip("ffmpeg with libtheora and libvorbis is not available")
    with open(SHORT_MOVIE, "rb") as file_handle:
        header = movie.parse_header(file_handle.read())
    output_path = os.path.join(SCRATCH, "test_movie.ogv")
    movie.transcode(SHORT_MOVIE, output_path, header)
    streams = movie.probe(output_path)
    assert sorted(stream["codec_type"] for stream in streams) == ["audio", "video"]
    tolerance = header["frame_milliseconds"] / 1000.0
    for stream in streams:
        assert abs(float(stream["duration"]) - header["duration"]) <= tolerance
    os.remove(output_path)
