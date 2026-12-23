import os
import struct

import pytest

from pipeline.games.rrf import cursors, entries, extract, fingerprint, fonts
from pipeline.games.rrf.cursors import CursorError
from pipeline.games.rrf.fonts import FontError
from pipeline.tlc import bitmap_font, pe_image, pe_resources, png_writer, resource_export
from pipeline.tlc.pe_image import PeFormatError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")
RENDER_DIR = os.path.join(REPO_ROOT, "work", "catalog", "rrf")

FONT_SHAPES = {(3328, 13): 2, (1855, 13): 1, (2618, 19): 3, (2058, 15): 2}
RETAIL_HOT_SPOTS = [(7, 0), (13, 0), (15, 0), (28, 3), (31, 15), (28, 28), (15, 31), (3, 28), (0, 15), (3, 3)]


def font_payload(glyphs, height=2, magic=b"FNT0", extra=b"", shift=0):
    widths = [0] * 256
    offsets = [0] * 256
    data = b""
    for code, (width, rows) in sorted(glyphs.items()):
        widths[code] = width
        offsets[code] = len(data) + shift
        data += rows
    return struct.pack("<4sH256H256H", magic, height, *widths, *offsets) + data + extra


GLYPHS = {65: (3, b"\xa0\x40"), 66: (10, b"\x80\x40\x01\x80")}


def test_font_decodes_to_the_portal_kind():
    font = fonts.decode(font_payload(GLYPHS))
    assert (font["atlas_width"], font["atlas_height"]) == (13, 2)
    ink = [ii for ii, value in enumerate(font["atlas"]) if value]
    assert ink == [0, 2, 3, 12, 14, 23, 24]
    assert [font["glyphs"][code]["advance"] for code in (64, 65, 66)] == [0, 3, 10]
    assert bitmap_font.measure(font, "AB@A") == 16
    width, height, pixels = bitmap_font.render(font, "A")
    assert (width, height, pixels) == (3, 2, bytes((255, 0, 255, 0, 255, 0)))
    assert set(font["metrics"]) >= set(bitmap_font.HEADER_FIELDS) - {"offset_width_table_offset", "row_words"}
    assert resource_export.font_entries(font)


@pytest.mark.parametrize(
    "payload",
    [
        b"FNT0",
        font_payload(GLYPHS, magic=b"FNT1"),
        font_payload(GLYPHS, shift=1),
        font_payload(GLYPHS, extra=b"\0"),
        font_payload(GLYPHS)[:-1],
        font_payload({}),
        font_payload(GLYPHS, height=0),
    ],
)
def test_malformed_font_fails(payload):
    with pytest.raises(FontError):
        fonts.decode(payload)


def cursor_blob(colors, masks, hot_spot=(1, 0), bits=1, palette=cursors.PALETTE):
    height = len(colors)
    header = struct.pack("<2H", *hot_spot)
    header += struct.pack("<IiiHHIIiiII", 40, 32, height * 2, 1, bits, 0, 0, 0, 0, 0, 0)
    rows = b"".join(struct.pack(">I", row) for row in [*reversed(colors), *reversed(masks)])
    return header + palette + rows


def test_cursor_round_trip():
    top = 0x80000000
    cursor = cursors.decode(cursor_blob([top, 0], [0x3FFFFFFF, 0x7FFFFFFF]))
    assert (cursor.width, cursor.height, cursor.hot_spot) == (32, 2, (1, 0))
    assert cursor.gray == b"\xff" + bytes(63)
    assert [ii for ii, value in enumerate(cursor.alpha) if value] == [0, 1, 32]
    assert cursor.png().startswith(png_writer.SIGNATURE)


@pytest.mark.parametrize(
    "blob",
    [
        b"",
        cursor_blob([0], [0], bits=4),
        cursor_blob([1], [1]),
        cursor_blob([0], [0], hot_spot=(32, 0)),
        cursor_blob([0], [0], palette=bytes(8)),
        cursor_blob([0], [0])[:-1],
        cursor_blob([], []),
    ],
)
def test_malformed_cursor_fails(blob):
    with pytest.raises(CursorError):
        cursors.decode(blob)


def test_cursor_group():
    group = struct.pack("<3H", 0, 2, 1) + struct.pack("<4HIH", 32, 64, 1, 1, 308, 7)
    assert cursors.cursor_id(group) == 7
    with pytest.raises(CursorError):
        cursors.cursor_id(group + bytes(14))
    with pytest.raises(CursorError):
        cursors.cursor_id(struct.pack("<3H", 0, 1, 1) + group[6:])


def executable(resource_section):
    header = bytearray(0x200)
    header[:2] = b"MZ"
    struct.pack_into("<I", header, 0x3C, 0x40)
    header[0x40:0x44] = b"PE\0\0"
    struct.pack_into("<H", header, 0x46, 1)
    struct.pack_into("<H", header, 0x54, 0x60)
    struct.pack_into("<I", header, 0x40 + 24 + 28, 0x400000)
    section = struct.pack("<8sIIII", b".rsrc", len(resource_section), 0x1000, len(resource_section), 0x200)
    header[0xB8 : 0xB8 + len(section)] = section
    return bytes(header) + resource_section


def directory(name, target, named=0):
    return struct.pack("<IIHHHH", 0, 0, 0, 0, named, 1 - named) + struct.pack("<II", name, target)


def resource_section(name=5, named=0, leaf_flag=0):
    high = 0x80000000
    parts = directory(1, high | 24) + directory(name, high | 48, named) + directory(1033, leaf_flag | 72)
    parts += struct.pack("<4I", 0x1000 + 96, 4, 0, 0) + struct.pack("<H", 2) + "OK".encode("utf-16-le") + bytes(2)
    return parts + b"data"


def test_pe_resources():
    assert pe_resources.read(pe_image.PeImage(executable(resource_section()))) == {1: {5: b"data"}}
    named = executable(resource_section(name=0x80000000 | 88, named=1))
    assert pe_resources.read(pe_image.PeImage(named)) == {1: {"OK": b"data"}}


@pytest.mark.parametrize("section", [resource_section(leaf_flag=0x80000000), resource_section()[:60]])
def test_malformed_pe_resources_fail(section):
    with pytest.raises(PeFormatError):
        pe_resources.read(pe_image.PeImage(executable(section)))


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    return extract.load(RRF_RETAIL_ROOT)


def test_retail_fonts(retail):
    shapes = {}
    os.makedirs(RENDER_DIR, exist_ok=True)
    for container_name, container in retail["entries"].items():
        for resource_id, entry in entries.decode_container(container, container_name).items():
            if entry["kind"] != entries.FONT:
                continue
            font = fonts.decode(entry["payload"])
            shape = (font["atlas_width"], font["atlas_height"])
            shapes[shape] = shapes.get(shape, 0) + 1
            image = png_writer.encode_l8(*bitmap_font.render(font, "Sample Text 123"))
            png_writer.write(os.path.join(RENDER_DIR, f"font_{resource_id}.png"), image)
    assert shapes == FONT_SHAPES


def test_retail_cursors(retail):
    found = cursors.decode_all(retail["file_bytes"][fingerprint.EXECUTABLE])
    os.makedirs(RENDER_DIR, exist_ok=True)
    for key, cursor in found.items():
        png_writer.write(os.path.join(RENDER_DIR, f"cursor_{key.replace(':', '_')}.png"), cursor.png())
    assert [cursor.hot_spot for cursor in found.values()] == RETAIL_HOT_SPOTS
    assert {(cursor.width, cursor.height) for cursor in found.values()} == {(32, 32)}
