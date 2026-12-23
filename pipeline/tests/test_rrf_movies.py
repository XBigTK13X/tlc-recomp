import os

import pytest

from pipeline.tlc import movie

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TRANSIT_DIRECTORY = os.path.join(REPO_ROOT, "airef", "games", "rrf", "DATA", "MOVIES", "TRANSIT")
CLOCK_DIRECTORY = os.path.join(REPO_ROOT, "airef", "games", "rrf", "DATA", "MOVIES", "CLOCKHRS")
SILENT_MOVIE = os.path.join(TRANSIT_DIRECTORY, "RTRUNINB.SMK")
SOUND_MOVIE = os.path.join(CLOCK_DIRECTORY, "CHSP03.SMK")
SCRATCH = os.path.join(REPO_ROOT, "work", "scratch", "rrf")


@pytest.mark.parametrize("source_path, stream_types", [(SOUND_MOVIE, ["audio", "video"]), (SILENT_MOVIE, ["video"])])
def test_retail_transcode_matches_streams_and_duration(source_path, stream_types):
    if not os.path.isfile(source_path):
        pytest.skip("RRF retail files are not present")
    try:
        movie.require_tools()
    except movie.MovieError:
        pytest.skip("ffmpeg with libtheora and libvorbis is not available")
    with open(source_path, "rb") as file_handle:
        header = movie.parse_header(file_handle.read())
    output_path = os.path.join(SCRATCH, "test_movie.ogv")
    movie.transcode(source_path, output_path, header)
    streams = movie.probe(output_path)
    assert sorted(stream["codec_type"] for stream in streams) == stream_types
    tolerance = header["frame_milliseconds"] / 1000.0
    for stream in streams:
        assert abs(float(stream["duration"]) - header["duration"]) <= tolerance
    os.remove(output_path)
