import os

import pytest
from PIL import Image

from pipeline.tests.conftest import REPO_ROOT
from pipeline.tlc import bitmap_font, png_writer

FONT_KEYS = ["FONT:50", "RR1_SND:500", "RR1_SND:501", "RR1_SND:502"]
RENDER_DIR = os.path.join(REPO_ROOT, "work", "catalog", "rr1", "fonts")


@pytest.fixture(scope="module")
def rr1_fonts(rr1_resources):
    return {key: bitmap_font.parse(blob) for key, blob in rr1_resources["NFNT"].items()}


def test_four_fonts_cover_all_chars(rr1_fonts):
    assert sorted(rr1_fonts) == FONT_KEYS
    for font in rr1_fonts.values():
        assert font["metrics"]["first_char"] == 0
        assert font["metrics"]["last_char"] == 255
        assert [glyph["code"] for glyph in font["glyphs"]] == list(range(256))
        assert len(font["atlas"]) == font["atlas_width"] * font["atlas_height"]


def test_big_sign_in_w(rr1_fonts):
    glyph = rr1_fonts["RR1_SND:500"]["glyphs"][ord("W")]
    assert glyph["width"] == 35
    assert glyph["advance"] == 37


def test_missing_glyph_uses_fallback(rr1_fonts):
    font = rr1_fonts["FONT:50"]
    missing = [glyph["code"] for glyph in font["glyphs"] if glyph["missing"]]
    assert missing
    assert bitmap_font.glyph_for(font, missing[0])["code"] == 254


@pytest.mark.parametrize("font_key", FONT_KEYS)
def test_render_reader_rabbit(rr1_fonts, font_key):
    font = rr1_fonts[font_key]
    width, height, pixels = bitmap_font.render(font, "Reader Rabbit")
    assert width == bitmap_font.measure(font, "Reader Rabbit") + max(0, -font["metrics"]["kern_max"])
    assert any(pixels)
    os.makedirs(RENDER_DIR, exist_ok=True)
    path = os.path.join(RENDER_DIR, f"reader_rabbit_{font_key.replace(':', '_')}.png")
    png_writer.write(path, png_writer.encode_l8(width, height, pixels))
    with Image.open(path) as image:
        assert image.size == (width, height)
        assert image.mode == "L"
