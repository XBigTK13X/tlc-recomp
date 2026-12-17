import os
import struct

import pytest

from pipeline.games.rrk import extract, graphics
from pipeline.games.rrk.graphics import GraphicsFormatError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
CATALOG_DIRECTORY = os.path.join(REPO_ROOT, "work", "catalog", "rrk")
BACKDROP_COUNT = 92
DISTINCT_PALETTES = 42


def encode_rle8(rows):
    data = bytearray()
    for row in reversed(rows):
        position = 0
        while position < len(row):
            run = 1
            while position + run < len(row) and row[position + run] == row[position] and run < 255:
                run += 1
            if run >= 2:
                data += bytes([run, row[position]])
                position += run
            else:
                literal = row[position : position + 3]
                if len(literal) >= 3 and len(set(literal)) == 3:
                    data += bytes([0, 3]) + bytes(literal) + b"\x00"
                    position += 3
                else:
                    data += bytes([1, row[position]])
                    position += 1
        data += b"\x00\x00"
    data += b"\x00\x01"
    return bytes(data)


def make_taf(rows, palette=None, compression=1, trailer=1, data=None, size_adjust=0):
    palette = palette if palette is not None else bytes(range(256)) * 3
    height = len(rows)
    width = len(rows[0])
    payload = data if data is not None else encode_rle8(rows)
    header = graphics.TAF_MAGIC + struct.pack("<HI", 1, 1) + palette
    frame = struct.pack("<HIIII", compression, width, height, len(payload) + size_adjust, trailer)
    return header + frame + payload


def make_descriptor(width, height, depth=8, kind=10):
    descriptor = bytearray(123)
    struct.pack_into("<IIII", descriptor, 0, 0x10001, kind, 1, 1)
    struct.pack_into("<IIII", descriptor, 44, width, height, depth, 125)
    return bytes(descriptor)


SAMPLE_ROWS = [
    bytes([1, 1, 1, 1, 2, 3, 4, 5]),
    bytes([9, 9, 9, 9, 9, 9, 9, 9]),
    bytes([0, 255, 0, 255, 0, 255, 7, 8]),
]


def test_synthetic_backdrop_round_trips_top_down():
    palette = bytes((index * 7) % 256 for index in range(768))
    backdrop = graphics.parse_backdrop(make_taf(SAMPLE_ROWS, palette))
    assert (backdrop.width, backdrop.height) == (8, 3)
    assert backdrop.palette == palette
    assert backdrop.indices == b"".join(SAMPLE_ROWS)
    assert backdrop.rgb_palette()[1] == (21, 28, 35)


def test_odd_literal_run_is_padded():
    data = bytes([5, 0]) + b"\x00\x00" + bytes([0, 3, 4, 5, 6, 0, 2, 9]) + b"\x00\x01"
    backdrop = graphics.parse_backdrop(make_taf([bytes([4, 5, 6, 9, 9]), bytes([0] * 5)], data=data))
    assert backdrop.indices[:5] == bytes([4, 5, 6, 9, 9])


def test_runtime_palette_forces_first_white_and_last_black():
    palette = bytes([1, 2, 3]) * 256
    realized = graphics.runtime_palette(palette)
    assert realized[:3] == b"\xff\xff\xff"
    assert realized[-3:] == b"\x00\x00\x00"
    assert realized[3:-3] == palette[3:-3]


def test_descriptor_fields_and_agreement():
    backdrop = graphics.parse_backdrop(make_taf(SAMPLE_ROWS))
    assert graphics.check_descriptor(backdrop, make_descriptor(0, 0)) == {
        "width": 0,
        "height": 0,
        "depth": 8,
        "frame_time": 125,
    }
    graphics.check_descriptor(backdrop, make_descriptor(8, 3))
    with pytest.raises(GraphicsFormatError):
        graphics.check_descriptor(backdrop, make_descriptor(640, 480))
    with pytest.raises(GraphicsFormatError):
        graphics.check_descriptor(backdrop, make_descriptor(8, 3, depth=4))
    with pytest.raises(GraphicsFormatError):
        graphics.check_descriptor(backdrop, make_descriptor(8, 3, kind=1))
    with pytest.raises(GraphicsFormatError):
        graphics.check_descriptor(backdrop, None)


def test_truncated_payload_fails():
    blob = make_taf(SAMPLE_ROWS)
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(blob[:-1])
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(blob[: graphics.HEADER_SIZE + 100])
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(make_taf(SAMPLE_ROWS, data=encode_rle8(SAMPLE_ROWS)[:-2], size_adjust=0))


def test_bad_headers_fail():
    good = make_taf(SAMPLE_ROWS)
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(b"XX" + good[2:])
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(good[:4] + struct.pack("<HI", 2, 1) + good[10:])
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(good[:4] + struct.pack("<HI", 1, 2) + good[10:])
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(make_taf(SAMPLE_ROWS, compression=0))
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(make_taf(SAMPLE_ROWS, trailer=2))
    with pytest.raises(GraphicsFormatError):
        graphics.parse_backdrop(make_taf(SAMPLE_ROWS, size_adjust=1))


@pytest.mark.parametrize(
    "data",
    [
        bytes([9, 1]) + b"\x00\x01",
        bytes([0, 2, 1, 1]) + b"\x00\x01",
        bytes([0, 4, 1, 2, 3]) + b"\x00\x01",
        b"\x00\x01" + b"\x00",
        bytes([4, 1]) * 5 + b"\x00\x01",
    ],
)
def test_malformed_rle_fails(data):
    with pytest.raises(GraphicsFormatError):
        graphics.decode_rle8(data, 8, 1)


def test_rle_rejects_rows_past_the_image():
    data = b"\x00\x00" * 3 + bytes([1, 1]) + b"\x00\x01"
    with pytest.raises(GraphicsFormatError):
        graphics.decode_rle8(data, 4, 2)


@pytest.fixture(scope="module")
def rrk_backdrops():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    return graphics.decode_all(extract.load(RRK_RETAIL_ROOT))


def test_retail_backdrops_decode_at_full_size(rrk_backdrops):
    assert len(rrk_backdrops) == BACKDROP_COUNT
    for backdrop in rrk_backdrops.values():
        assert (backdrop.width, backdrop.height) == (graphics.BACKDROP_WIDTH, graphics.BACKDROP_HEIGHT)
        assert len(backdrop.indices) == backdrop.width * backdrop.height
        assert len(backdrop.palette) == graphics.PALETTE_BYTES


def test_retail_palettes_are_per_image(rrk_backdrops):
    assert len({backdrop.palette for backdrop in rrk_backdrops.values()}) == DISTINCT_PALETTES


def test_retail_reserved_slots_are_placeholders(rrk_backdrops):
    for backdrop in rrk_backdrops.values():
        colors = backdrop.rgb_palette()
        assert colors[0] == (255, 255, 255)
        assert colors[255] == (0, 0, 0)
        assert len(set(colors[1:10])) == 1


def test_retail_contact_sheet(rrk_backdrops):
    from PIL import Image

    names = sorted(rrk_backdrops)
    columns = 8
    thumb_width, thumb_height = 160, 120
    rows = (len(names) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * thumb_width, rows * thumb_height))
    for position, name in enumerate(names):
        backdrop = rrk_backdrops[name]
        image = Image.frombytes("P", (backdrop.width, backdrop.height), backdrop.indices)
        image.putpalette(graphics.runtime_palette(backdrop.palette))
        thumbnail = image.convert("RGB").resize((thumb_width, thumb_height))
        sheet.paste(thumbnail, ((position % columns) * thumb_width, (position // columns) * thumb_height))
    os.makedirs(CATALOG_DIRECTORY, exist_ok=True)
    sheet.save(os.path.join(CATALOG_DIRECTORY, "backdrops.png"))
    with open(os.path.join(CATALOG_DIRECTORY, "backdrops.txt"), "w") as handle:
        handle.write("\n".join(f"{position}\t{name}" for position, name in enumerate(names)) + "\n")
