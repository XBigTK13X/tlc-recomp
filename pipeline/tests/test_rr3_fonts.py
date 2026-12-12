import os
import struct

import pytest

from pipeline.games.rr3 import fonts
from pipeline.tlc import bitmap_font, ne_container, png_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_GAME_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d", "RR3WIN32")
SCRATCH_DIR = os.path.join(REPO_ROOT, "work", "scratch", "rr3", "fonts")

EXPECTED_FONTS = {
    1: {"size": 4096, "height": 17, "ascent": 14, "descent": 3, "kern_max": -2, "width_max": 23},
    2: {"size": 6144, "height": 22, "ascent": 18, "descent": 4, "kern_max": -3, "width_max": 30},
}


def synthetic_font(first_char=0, last_char=255, font_type=0x9000, pad_to=512, tail=b""):
    char_count = last_char - first_char + 1
    entry_count = char_count + 2
    row_words = 2
    height = 2
    strike = bytes([0xF0, 0x0F, 0xF0, 0x0F]) * height
    locations = [0] * entry_count
    for index in range(ord("A") - first_char + 1, entry_count):
        locations[index] = 4
    widths = [0xFFFF] * entry_count
    widths[ord("A") - first_char] = (5 << 8) | 1
    widths[last_char - first_char - 1] = (3 << 8) | 0
    widths[last_char - first_char] = (3 << 8) | 0
    header_words = [
        font_type, first_char, last_char, 5, 0xFFFF, 0, 4, height,
        0, 1, 1, 0, row_words,
    ]
    owt_word = (26 - 16 + len(strike) + entry_count * 2) // 2
    header_words[8] = owt_word
    blob = struct.pack("<13H", *header_words) + strike
    blob += struct.pack(f"<{entry_count}H", *locations)
    blob += struct.pack(f"<{entry_count}H", *widths) + tail
    return blob + bytes(-len(blob) % pad_to if pad_to else 0)


def test_synthetic_font_parses():
    font = fonts.parse(synthetic_font())
    assert len(font["glyphs"]) == 256
    assert font["atlas_height"] == 2
    assert font["metrics"]["fallback_code"] == 254
    assert font["glyphs"][ord("A")]["advance"] == 5


@pytest.mark.parametrize(
    "blob",
    [
        synthetic_font(font_type=0x8000),
        synthetic_font(first_char=32, last_char=126),
        synthetic_font(tail=b"\x01"),
        synthetic_font(pad_to=0) + b"\x00" * 3,
        b"\x00" * 10,
    ],
)
def test_bad_fonts_fail(blob):
    with pytest.raises(fonts.FontFormatError):
        fonts.parse(blob)


def test_tail_of_a_full_sector_fails():
    blob = synthetic_font() + bytes(512)
    with pytest.raises(fonts.FontFormatError):
        fonts.parse(blob)


def retail_fonts():
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    parsed = ne_container.read(os.path.join(RR3_GAME_ROOT, "RR300.DLL"))
    return parsed["types"]["FNT_"]


def test_retail_fonts_parse_with_expected_metrics():
    blobs = retail_fonts()
    assert sorted(blobs) == [1, 2]
    for resource_id, blob in blobs.items():
        expected = EXPECTED_FONTS[resource_id]
        font = fonts.parse(blob)
        metrics = font["metrics"]
        assert len(blob) == expected["size"]
        assert len(font["glyphs"]) == 256
        assert font["atlas_height"] == expected["height"]
        for key in ("ascent", "descent", "kern_max", "width_max"):
            assert metrics[key] == expected[key]
        printable = [bitmap_font.glyph_for(font, code) for code in range(33, 127)]
        assert all(not glyph["missing"] and glyph["width"] > 0 for glyph in printable)
        assert font["glyphs"][32]["advance"] > 0
        assert sum(glyph["missing"] for glyph in font["glyphs"]) == 43


def test_retail_render_contact_sheets():
    for resource_id, blob in retail_fonts().items():
        font = fonts.parse(blob)
        text = "".join(chr(code) for code in range(33, 127))
        width, height, pixels = bitmap_font.render(font, text)
        assert any(pixels)
        os.makedirs(SCRATCH_DIR, exist_ok=True)
        png_writer.write(os.path.join(SCRATCH_DIR, f"font_{resource_id}.png"), png_writer.encode_l8(width, height, pixels))
