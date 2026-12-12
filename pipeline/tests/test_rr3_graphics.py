import os
import struct

import pytest

from pipeline.games.rr3 import graphics
from pipeline.tlc import ne_container

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_GAME_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d", "RR3WIN32")
CONTAINERS = ["RR30%d" % index for index in range(8)]


def build_image(width, height, body, packed=True, left=0, top=0, pad_to=512):
    header = bytearray(graphics.IMAGE_DATA_OFFSET)
    struct.pack_into("<Hhhhh", header, 4, width | 0x8000, left, top, left + width, top + height)
    struct.pack_into("<H", header, 0x10, 10 if packed else 0)
    struct.pack_into("<HH", header, 0x2E, height, width)
    blob = bytes(header) + body
    if pad_to:
        blob += bytes(-len(blob) % pad_to)
    return blob


ROW_END = bytes((0, 0))
IMAGE_END = bytes((0, 1))


def test_palette_reads_three_byte_entries():
    blob = bytes((1, 2, 3, 4, 5, 6)) + bytes(768 - 6) + bytes(256)
    colors = graphics.parse_palette(blob)
    assert len(colors) == 256
    assert colors[0] == (1, 2, 3)
    assert colors[1] == (4, 5, 6)
    assert colors[255] == (0, 0, 0)


@pytest.mark.parametrize("size", [0, 767, 768, 1023, 1025])
def test_palette_rejects_bad_size(size):
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_palette(bytes(size))


def test_palette_rejects_trailing_garbage():
    blob = bytearray(1024)
    blob[1000] = 1
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_palette(bytes(blob))


def test_packed_runs_literals_and_rows():
    body = bytes((3, 7)) + ROW_END + bytes((0, 3, 1, 2, 3, 0)) + ROW_END + IMAGE_END
    image = graphics.parse_image(build_image(3, 2, body))
    assert image.width == 3 and image.height == 2
    assert image.indices == bytes((7, 7, 7, 1, 2, 3))
    assert image.covered == b"\xff" * 6
    assert image.packed is True
    assert image.skip_count == 0


def test_literal_of_odd_length_is_padded_even():
    body = bytes((0, 3, 5, 6, 7, 0)) + ROW_END + IMAGE_END
    image = graphics.parse_image(build_image(3, 1, body))
    assert image.indices == bytes((5, 6, 7))


def test_literal_of_even_length_has_no_pad():
    body = bytes((0, 4, 5, 6, 7, 8)) + ROW_END + IMAGE_END
    image = graphics.parse_image(build_image(4, 1, body))
    assert image.indices == bytes((5, 6, 7, 8))


def test_delta_skips_and_leaves_pixels_uncovered():
    body = bytes((1, 9, 0, 2, 2, 0, 1, 9)) + ROW_END + IMAGE_END
    image = graphics.parse_image(build_image(4, 1, body))
    assert image.indices == bytes((9, 0, 0, 9))
    assert image.covered == bytes((255, 0, 0, 255))
    assert image.skip_count == 1


def test_delta_down_rows():
    image = graphics.parse_image(build_image(2, 3, bytes((2, 4)) + ROW_END + bytes((0, 2, 0, 1, 2, 5)) + ROW_END + IMAGE_END))
    assert image.indices == bytes((4, 4, 0, 0, 5, 5))
    assert image.covered == bytes((255, 255, 0, 0, 255, 255))


def test_flat_image_reads_raw_rows():
    image = graphics.parse_image(build_image(2, 2, bytes((1, 2, 3, 4)), packed=False))
    assert image.indices == bytes((1, 2, 3, 4))
    assert image.packed is False


def test_flat_image_truncated():
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(build_image(2, 2, bytes((1, 2, 3)), packed=False, pad_to=0))


def test_truncated_header():
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(bytes(20))


def test_packed_truncated_before_end():
    blob = build_image(3, 1, bytes((3, 7)) + ROW_END, pad_to=0)
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(blob)


def test_packed_truncated_literal():
    blob = build_image(3, 1, bytes((0, 3, 1)), pad_to=0)
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(blob)


def test_run_crossing_row_edge():
    body = bytes((4, 7)) + ROW_END + IMAGE_END
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(build_image(3, 1, body))


def test_missing_row_end():
    body = bytes((3, 7)) + IMAGE_END
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(build_image(3, 1, body))


def test_bad_size_fields():
    blob = bytearray(build_image(3, 1, bytes((3, 7)) + ROW_END + IMAGE_END))
    struct.pack_into("<H", blob, 0x30, 4)
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(bytes(blob))
    blob = bytearray(build_image(3, 1, bytes((3, 7)) + ROW_END + IMAGE_END))
    struct.pack_into("<H", blob, 4, 3)
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(bytes(blob))


def test_trailing_garbage():
    blob = bytearray(build_image(3, 1, bytes((3, 7)) + ROW_END + IMAGE_END))
    blob[-1] = 1
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(bytes(blob))


def test_trailing_padding_of_a_full_block_is_unread_payload():
    blob = build_image(3, 1, bytes((3, 7)) + ROW_END + IMAGE_END) + bytes(512)
    with pytest.raises(graphics.GraphicsFormatError):
        graphics.parse_image(blob)


def test_is_still_rejects_sequence_table():
    assert graphics.is_still(build_image(3, 1, bytes((3, 7)) + ROW_END + IMAGE_END))
    assert not graphics.is_still(bytes((12, 0)) + bytes(600))


def retail_containers():
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    return {name: ne_container.read(os.path.join(RR3_GAME_ROOT, name + ".DLL")) for name in CONTAINERS}


def test_retail_palettes_all_decode_and_share_one_table():
    containers = retail_containers()
    palettes = []
    for parsed in containers.values():
        palettes.extend(parsed["types"]["RRGB"].values())
    assert len(palettes) == 43
    assert len({bytes(blob) for blob in palettes}) == 1
    colors = graphics.parse_palette(palettes[0])
    assert len(colors) == 256
    assert max(max(color) for color in colors) == 252


def test_retail_stills_decode_without_unread_payload():
    containers = retail_containers()
    decoded = []
    sequences = 0
    for parsed in containers.values():
        for blob in parsed["types"]["GGGG"].values():
            if graphics.is_still(blob):
                decoded.append(graphics.parse_image(blob))
            else:
                sequences += 1
    assert len(decoded) == 79
    assert sequences == 173
    backgrounds = [image for image in decoded if image.width == 512]
    assert len(backgrounds) == 27
    assert all(image.height == 384 for image in backgrounds)
    assert all(image.packed for image in decoded)
    assert all(image.skip_count == 0 for image in decoded)
    assert all(image.covered.count(0) == 0 for image in decoded)
