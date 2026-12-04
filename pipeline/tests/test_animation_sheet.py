import pytest

from pipeline.tlc import animation_sheet, cel_rle

EXPECTED_OPCODE_HISTOGRAM = {
    -1: 427,
    -2: 85,
    -3: 995,
    -4: 377,
    -5: 2,
    -6: 30,
    -7: 63,
    -10: 48,
    -11: 1,
    -12: 100,
    -19: 61,
    -20: 61,
    -21: 10,
    "callback": 145,
}


@pytest.fixture(scope="module")
def rr1_sheets(rr1_resources):
    return {key: animation_sheet.parse(blob) for key, blob in rr1_resources["ASEQ"].items()}


def test_all_sheets_parse(rr1_sheets):
    assert len(rr1_sheets) == 273
    for sheet in rr1_sheets.values():
        assert sheet["meta"][0] == 10
        assert sheet["meta"][1] == 10
        assert len(sheet["tracks"]) == sheet["track_count"]
        assert len(sheet["cels"]) == sheet["cel_count"]


def test_known_events(rr1_sheets):
    track = rr1_sheets["RR1_256:500"]["tracks"][0]
    assert track[0] == {"x": 393, "y": 0, "code": 0, "flags": 0}
    assert track[27]["code"] == -1


def test_opcode_histogram(rr1_sheets):
    total = {}
    for sheet in rr1_sheets.values():
        for key, count in animation_sheet.opcode_histogram(sheet["tracks"]).items():
            total[key] = total.get(key, 0) + count
    assert total == EXPECTED_OPCODE_HISTOGRAM


def test_opaque_white_pixel_count(rr1_sheets):
    count = 0
    for sheet in rr1_sheets.values():
        for cel in sheet["cels"]:
            count += sum(1 for index, alpha in zip(cel["indices"], cel["alpha"]) if alpha and index == 0)
    assert count == 639542


def test_compression_type_counts(rr1_sheets):
    counts = {}
    for sheet in rr1_sheets.values():
        for cel in sheet["cels"]:
            counts[cel["compression_type"]] = counts.get(cel["compression_type"], 0) + 1
    assert counts == {1: 55, 4: 2396}


def test_rle_decodes_all_run_kinds():
    stream = bytes([0x00, 2, 0xFF, 7, 3, 2, 9, 0])
    indices, alpha, consumed = cel_rle.decode(stream, 7, 1)
    assert indices == bytes([0, 0, 7, 7, 7, 9, 0])
    assert alpha == bytes([0, 0, 255, 255, 255, 255, 255])
    assert consumed == len(stream)


def test_rle_rejects_short_stream():
    with pytest.raises(cel_rle.CelFormatError):
        cel_rle.decode(bytes([0xFF, 1, 3]), 2, 2)


def test_rle_rejects_overrun():
    with pytest.raises(cel_rle.CelFormatError):
        cel_rle.decode(bytes([0xFF, 1, 5]), 2, 2)


def test_rle_rejects_run_crossing_row():
    with pytest.raises(cel_rle.CelFormatError):
        cel_rle.decode(bytes([0x00, 1, 0xFF, 1, 2, 0xFF, 1, 1]), 2, 2)


def test_rejects_unknown_compression(rr1_resources):
    blob = bytearray(rr1_resources["ASEQ"]["RR1_256:500"])
    sheet = animation_sheet.parse(bytes(blob))
    blob[sheet["data_base"]] = 7
    with pytest.raises(animation_sheet.SheetFormatError):
        animation_sheet.parse(bytes(blob))


def test_absolute_coordinate_hint():
    relative = [[{"x": 0, "y": 0, "code": -3, "flags": 0}, {"x": 0, "y": 0, "code": 0, "flags": 0}]]
    absolute = [[{"x": 0, "y": 0, "code": -6, "flags": 0}, {"x": 393, "y": 0, "code": 0, "flags": 0}]]
    assert animation_sheet.uses_absolute_coordinates(relative) is False
    assert animation_sheet.uses_absolute_coordinates(absolute) is True
    assert animation_sheet.event_bounds(absolute[0:1]) == {"min_x": 393, "min_y": 0, "max_x": 393, "max_y": 0}
