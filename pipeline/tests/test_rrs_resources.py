import collections
import os
import struct

import pytest

from pipeline.games.rrs import extract, fingerprint, palettes, resources
from pipeline.tests.conftest import REPO_ROOT
from pipeline.tests.test_rrs_loader import EXPECTED_TOTALS, ne_bytes, rrs_loaded
from pipeline.tlc import bitmap_font, cursors, palette, png_writer
from pipeline.tlc.sound import SoundFormatError

RENDER_DIR = os.path.join(REPO_ROOT, "work", "catalog", "rrs", "cursors")
RETAIL_HOT_SPOTS = {1: (5, 8), 2: (5, 8), 3: (16, 16), 4: (16, 16), 1127: (0, 0), 1128: (0, 0)}
RETAIL_CHARACTER_HEIGHTS = {"BEZEL:1012": 15, "BEZEL:1018": 23, "BEZEL:1024": 30, "BEZEL:2018": 19}
RETAIL_SOUND_FORMATS = {"22050Hz_8bit_1ch": 1039, "22255Hz_8bit_1ch": 1}
SIGN_IN_PALETTE = "SIGNIN:30200"


def palette_blob(low_bytes, high_byte):
    return b"".join(bytes((value, high_byte)) for color in low_bytes for value in color)


def sound_blob(channels=1, bits=8, tag=1, tail=b""):
    frame_size = channels * bits // 8
    samples = bytes(frame_size * 4)
    body = b"WAVEfmt " + struct.pack("<IHHIIHH", 16, tag, channels, 22050, 22050 * frame_size, frame_size, bits)
    body += b"data" + struct.pack("<I", len(samples)) + samples
    return b"RIFF" + struct.pack("<I", len(body)) + body + tail


def font_blob(first_character=0, tail=b""):
    character_count = 256 - first_character
    table_words = character_count + 2
    height = 2
    offset_words = (bitmap_font.HEADER_SIZE + 2 * height + table_words * 2 - 16) // 2
    header = struct.pack(bitmap_font.HEADER_FORMAT, 0x9000, first_character, 255, 1, 0, 0, 1, height, offset_words, 1, 1, 0, 1)
    locations = struct.pack(f"<{table_words}H", 0, *[1] * (table_words - 1))
    return header + b"\x80\x00" * height + locations + struct.pack(f"<{table_words}H", *[0x0200] * table_words) + tail


def cursor_blob(colors, masks, hot_spot):
    header = struct.pack("<2HIiiHHIIiiII", *hot_spot, 40, 32, len(colors) * 2, 1, 1, 0, 0, 0, 0, 0, 0)
    return header + cursors.PALETTE + b"".join(struct.pack(">I", row) for row in [*reversed(colors), *reversed(masks)])


def test_palette_reads_the_low_byte():
    blob = palette_blob([(slot, slot // 2, 255 - slot) for slot in range(256)], 77)
    colors = palettes.parse(blob)
    assert colors[10:246] == [(slot, slot // 2, 255 - slot) for slot in range(10, 246)]
    assert palette.parse(blob) == [(77, 77, 77)] * 256
    assert colors[0] == (0, 0, 0)
    assert colors[255] == (255, 255, 255)
    assert (colors[1], colors[9], colors[246]) == ((128, 0, 0), (166, 202, 240), (255, 251, 240))
    with pytest.raises(palette.PaletteFormatError):
        palettes.parse(blob[:-1])
    with pytest.raises(palette.PaletteFormatError):
        palettes.parse(blob + b"\0")


def test_sign_in_colors_are_kept():
    kept = palettes.after_sign_in(["screen"] * 256, ["sign in"] * 256)
    assert [slot for slot in range(256) if kept[slot] == "screen"] == list(range(30, 192))


def test_font_is_indexed_by_character_code():
    font = resources.parse("NFNT", font_blob(tail=bytes(8)))
    assert len(font["glyphs"]) == 256
    assert (font["glyphs"][0]["width"], font["glyphs"][0]["advance"]) == (1, 2)
    with pytest.raises(resources.ResourceFormatError, match="indexed by character code"):
        resources.parse("NFNT", font_blob(first_character=32))
    with pytest.raises(resources.ResourceFormatError, match="nonzero bytes"):
        resources.parse("NFNT", font_blob(tail=b"\1"))


def test_sound_is_eight_bit_mono():
    parsed = resources.parse("WAVE", sound_blob(tail=bytes(4)))
    assert (parsed["rate"], parsed["frame_count"], parsed["riff"]) == (22050, 4, sound_blob())
    for changes in ({"channels": 2}, {"bits": 16}):
        with pytest.raises(resources.ResourceFormatError, match="not 8-bit mono"):
            resources.parse("WAVE", sound_blob(**changes))
    with pytest.raises(resources.ResourceFormatError, match="nonzero bytes"):
        resources.parse("WAVE", sound_blob(tail=b"\1"))
    with pytest.raises(SoundFormatError):
        resources.parse("WAVE", sound_blob(tag=2))


def test_cursor_round_trip():
    cursor = cursors.decode(cursor_blob([0x80000000, 0], [0x3FFFFFFF, 0x7FFFFFFF], (3, 1)))
    assert (cursor.width, cursor.height, cursor.hot_spot) == (32, 2, (3, 1))
    assert [slot for slot, value in enumerate(cursor.gray) if value] == [0]
    assert [slot for slot, value in enumerate(cursor.alpha) if value] == [0, 1, 32]


def test_type_dispatch():
    assert set(resources.READERS) == set(EXPECTED_TOTALS)
    with pytest.raises(resources.UnknownResourceTypeError, match="PMAP"):
        resources.parse("PMAP", b"")


def test_unknown_type_stops_the_loader():
    with pytest.raises(resources.UnknownResourceTypeError, match="DATA/A.RSC: unknown resource type PMAP"):
        extract.collect_resources({"DATA/A.RSC": ne_bytes([5], type_name=b"PMAP")})


def test_retail_palettes(rrs_loaded):
    entries = rrs_loaded["resources"]["RRGB"]
    colors = {key: resources.parse("RRGB", blob) for key, blob in entries.items()}
    assert len(colors) == EXPECTED_TOTALS["RRGB"]
    assert sum(blob[::2] != blob[1::2] for blob in entries.values()) == 285
    assert all(palette.parse(blob, palette.LOW_BYTE)[0] == (255, 255, 255) for blob in entries.values())
    assert all(palette.parse(blob, palette.LOW_BYTE)[255] == (0, 0, 0) for blob in entries.values())
    drawn = {color for entry in colors.values() for color in entry[10:246]}
    assert not drawn & {(0, 0, 0), (255, 255, 255)}
    shared = [entry[10:30] + entry[192:246] for entry in colors.values()]
    sign_in = colors[SIGN_IN_PALETTE]
    assert shared.count(sign_in[10:30] + sign_in[192:246]) == 2


def test_retail_fonts(rrs_loaded):
    fonts = {key: resources.parse("NFNT", blob) for key, blob in rrs_loaded["resources"]["NFNT"].items()}
    assert {key: font["atlas_height"] for key, font in fonts.items()} == RETAIL_CHARACTER_HEIGHTS
    for font in fonts.values():
        assert font["metrics"]["ascent"] + font["metrics"]["descent"] == font["atlas_height"]
        assert not font["glyphs"][font["metrics"]["fallback_code"]]["missing"]


def test_retail_sounds(rrs_loaded):
    formats = collections.Counter()
    for blob in rrs_loaded["resources"]["WAVE"].values():
        parsed = resources.parse("WAVE", blob)
        assert parsed["chunks"] == ["fmt ", "data"]
        formats[f"{parsed['rate']}Hz_{parsed['bits']}bit_{parsed['channels']}ch"] += 1
    assert formats == RETAIL_SOUND_FORMATS


def test_retail_cursors(rrs_loaded):
    found = resources.read_cursors(rrs_loaded["file_bytes"][fingerprint.EXECUTABLE])
    os.makedirs(RENDER_DIR, exist_ok=True)
    for group_id, cursor in found.items():
        png_writer.write(os.path.join(RENDER_DIR, f"cursor_{group_id}.png"), cursor.png())
    assert {group_id: cursor.hot_spot for group_id, cursor in found.items()} == RETAIL_HOT_SPOTS
    assert {(cursor.width, cursor.height) for cursor in found.values()} == {(32, 32)}
