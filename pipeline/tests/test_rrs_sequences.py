import collections
import struct

import pytest

from pipeline.games.rrs import resources, sequences
from pipeline.tests.test_rrs_loader import rrs_loaded
from pipeline.tlc import animation_sheet
from pipeline.tlc.animation_sheet import SheetFormatError

HEADER_TAIL = struct.pack("<HH", 15, 1)
SMALL_CEL = (2, 2, bytes([0x00, 1, 1, 9, 0xFF, 7, 2]))
RETAIL_FRAME_RATES = {6: 2, 8: 630, 30: 133, 34: 1}
RETAIL_COMMANDS = {-1: 766, -2: 464, -4: 480, -500: 65, -505: 3, -507: 9}
RETAIL_CEL_COUNT = 4733
RETAIL_BACKGROUND_COUNT = 313
RETAIL_ANCHORED_COUNT = 431


def cel_blob(width, height, stream, compression_type=4):
    return struct.pack("<HHH", compression_type, width, height) + stream


def sequence_blob(events, cels=(SMALL_CEL,), rate=8, big_endian=0, anchor=b"\0\0\0\0", tail=b"", header_tail=HEADER_TAIL):
    cel_blobs = [cel_blob(*cel) for cel in cels]
    offsets = [sum(len(blob) for blob in cel_blobs[:index]) for index in range(len(cel_blobs))]
    blob = struct.pack("<HHBB", 1, len(cels), rate, big_endian) + header_tail
    blob += struct.pack(f"<{len(offsets)}I", *offsets) + anchor
    blob += struct.pack("<H", len(events)) + b"".join(struct.pack("<hhhH", *event) for event in events)
    return blob + b"".join(cel_blobs) + tail


def full_stage_cel(first_run=b"\xff\x05\x80"):
    return (640, 480, (first_run + b"\xff\x05\x80" * 4) * 480)


STILL = [(0, 0, 0, 0), (0, 0, -1, 0)]


def test_header_and_timing():
    sheet = sequences.parse(sequence_blob(STILL, rate=30, tail=bytes(5)))
    assert (sheet["frames_per_second"], sheet["frame_milliseconds"]) == (30, 33)
    assert sequences.parse(sequence_blob(STILL, rate=8))["frame_milliseconds"] == 125
    assert (sheet["track_count"], sheet["cel_count"], sheet["anchor"]) == (1, 1, [0, 0])


@pytest.mark.parametrize(
    "anchor, expected",
    [
        (bytes([0x34, 0x56, 0x00, 0]), [0x34, 0x56]),
        (bytes([0x34, 0x56, 0x12, 0]), [0x234, 0x156]),
        (bytes([0x05, 0x07, 0x88, 0]), [-5, -7]),
        (bytes([0x00, 0x00, 0x88, 0]), [0x800, 0x800]),
    ],
)
def test_anchor(anchor, expected):
    blob = sequence_blob(STILL, anchor=anchor)
    assert sequences.parse(blob)["anchor"] == expected
    with pytest.raises(SheetFormatError, match="placeholders"):
        animation_sheet.parse(blob)


def test_shared_reader_output_is_unchanged_without_the_variant():
    sheet = animation_sheet.parse(sequence_blob(STILL))
    assert "anchor" not in sheet
    assert "cels_end" not in sheet


def test_cel_rows_and_transparency():
    cel = sequences.parse(sequence_blob(STILL))["cels"][0]
    assert cel["indices"] == bytes([0, 9, 7, 7])
    assert cel["alpha"] == bytes([0, 255, 255, 255])


def test_commands_keep_their_place():
    events = [(0, 0, -4, 0), (3, -4, 0, 777), (100, 15005, -500, 2), (1, 8, -5, 0), (1, 2, -7, 0), (0, 0, -2, 0), (0, 0, -1, 0)]
    track = sequences.parse(sequence_blob(events))["tracks"][0]
    assert [event["code"] for event in track] == [-4, 0, -500, -505, -507, -2, -1]
    assert track[1] == {"x": 3, "y": -4, "code": 0, "flags": 0}
    assert track[2] == {"x": 100, "y": 15005, "code": -500, "flags": 2}
    assert (track[4]["x"], track[4]["y"]) == (1, 2)


@pytest.mark.parametrize(
    "blob, message",
    [
        (sequence_blob([(0, 0, -3, 0), *STILL]), "unknown sequence command -3"),
        (sequence_blob([(0, 0, -101, 5), *STILL]), "unknown sequence command -101"),
        (sequence_blob([(0, 0, 0, 0)]), "end command"),
        (sequence_blob([*STILL, *STILL]), "end command"),
        (sequence_blob([(0, 0, -1, 0)]), "draws no cel"),
        (sequence_blob([(0, 0, 1, 0), (0, 0, -1, 0)]), "missing cel"),
        (sequence_blob([(9, 0, -7, 0), *STILL]), "missing event"),
        (sequence_blob(STILL, rate=0), "frame rate"),
        (sequence_blob(STILL, big_endian=1), "big-endian"),
        (sequence_blob(STILL, header_tail=bytes(4)), "header words"),
        (sequence_blob(STILL, anchor=bytes([0, 0, 0, 1])), "fourth byte"),
        (sequence_blob(STILL, cels=[(*SMALL_CEL, 1)]), "compression type 1"),
        (sequence_blob(STILL, tail=b"\0\1"), "after the last cel"),
        (sequence_blob(STILL)[:-3], "cel 0"),
    ],
)
def test_rejects(blob, message):
    with pytest.raises(SheetFormatError, match=message):
        sequences.parse(blob)


def test_rejects_a_second_track():
    blob = struct.pack("<HHBB", 2, 0, 8, 0) + HEADER_TAIL + bytes(8)
    with pytest.raises(SheetFormatError, match="2 tracks"):
        sequences.parse(blob + bytes(4))


def test_background():
    sheet = sequences.parse(sequence_blob(STILL, cels=[full_stage_cel()]))
    picture = sequences.background(sheet)
    assert (picture["width"], picture["height"], picture["indices"]) == (640, 480, bytes([5]) * 640 * 480)
    assert not sequences.is_background(sequences.parse(sequence_blob(STILL)))
    with pytest.raises(SheetFormatError, match="full-stage"):
        sequences.background(sequences.parse(sequence_blob(STILL)))
    with pytest.raises(SheetFormatError, match="transparent"):
        sequences.background(sequences.parse(sequence_blob(STILL, cels=[full_stage_cel(b"\x00\x80")])))


def test_retail_sequences(rrs_loaded):
    sheets = {key: resources.parse("ASEQ", blob) for key, blob in rrs_loaded["resources"]["ASEQ"].items()}
    assert len(sheets) == 766
    assert collections.Counter(sheet["frames_per_second"] for sheet in sheets.values()) == RETAIL_FRAME_RATES
    commands = collections.Counter(
        event["code"] for sheet in sheets.values() for event in sheet["tracks"][0] if event["code"] < 0
    )
    assert commands == RETAIL_COMMANDS
    assert sum(sheet["cel_count"] for sheet in sheets.values()) == RETAIL_CEL_COUNT
    assert sum(any(sheet["anchor"]) for sheet in sheets.values()) == RETAIL_ANCHORED_COUNT
    backgrounds = [key for key, sheet in sheets.items() if sequences.is_background(sheet)]
    assert len(backgrounds) == RETAIL_BACKGROUND_COUNT
    for key in backgrounds:
        assert len(sequences.background(sheets[key])["indices"]) == 640 * 480
        assert sheets[key]["anchor"] == [0, 0]
