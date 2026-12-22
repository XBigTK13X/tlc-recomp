import collections
import os
import struct

import pytest

from pipeline.games.rrf import entries, extract, pictures
from pipeline.games.rrf.pictures import PictureError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")
CATALOG_DIRECTORY = os.path.join(REPO_ROOT, "work", "catalog", "rrf")

CEL_KINDS = (entries.ANIMATION, entries.CHARACTER, entries.PICTURE)
SCREEN_SIZE = (640, 480)
ORIENTATION_PICTURE = "HD:501"
CEL_COUNT = 5294
EMPTY_COUNT = 12
FULL_SCREEN_COUNT = 35
ENCODING_COUNTS = {pictures.ENCODING_RAW: 101, pictures.ENCODING_RUNS: 5193}
OTHER_TRANSPARENT_COUNTS = {2: 1, 3: 3, 74: 144}
THUMBNAIL_SIZE = (64, 64)
SHEET_COLUMNS = 40
SHEET_ROWS = 25


def picture_header(width, height, encoding, transparent_index=1, reserved=0, magic=b"P800"):
    return pictures.HEADER.pack(magic, width, height, transparent_index, encoding, reserved)


def run_picture(width, rows, size_change=0, offset_change=0, **header_fields):
    offset = 4 + 4 * len(rows)
    offsets = []
    for row in rows:
        offsets.append(offset)
        offset += len(row)
    offsets[-1] += offset_change
    table = struct.pack(f"<{len(rows) + 1}I", offset + size_change, *offsets)
    header = picture_header(width, len(rows), pictures.ENCODING_RUNS, **header_fields)
    return header + table + b"".join(rows)


ROWS = [b"\x83\x07\x02\x01\x09", b"\x05\x01\x02\x03\x04\x05", b"\x81\x01\x84\x08"]
PIXELS = bytes([7, 7, 7, 1, 9, 1, 2, 3, 4, 5, 1, 8, 8, 8, 8])


def test_raw_picture_rows_are_top_down():
    picture = pictures.decode(picture_header(3, 2, pictures.ENCODING_RAW, transparent_index=5) + bytes([1, 2, 3, 4, 5, 6]))
    assert (picture.width, picture.height, picture.encoding, picture.transparent_index) == (3, 2, 0, 5)
    assert picture.indices == bytes([1, 2, 3, 4, 5, 6])
    assert picture.alpha() == bytes([255, 255, 255, 255, 0, 255])


def test_run_picture():
    picture = pictures.decode(run_picture(5, ROWS))
    assert (picture.width, picture.height, picture.encoding, picture.transparent_index) == (5, 3, 2, 1)
    assert picture.indices == PIXELS


def test_transparent_index_is_per_picture():
    picture = pictures.decode(run_picture(5, ROWS, transparent_index=8))
    assert picture.alpha() == bytes(0 if index == 8 else 255 for index in PIXELS)


def test_longest_runs():
    picture = pictures.decode(run_picture(254, [b"\xff\x04\x7f" + bytes(range(127))]))
    assert picture.indices == b"\x04" * 127 + bytes(range(127))


def test_read_at_stops_at_the_picture_end():
    blob = run_picture(5, ROWS)
    picture = pictures.read_at(b"before" + blob + b"after", 6)
    assert picture.indices == PIXELS
    assert picture.size == len(blob)


def test_empty_picture_is_only_a_header():
    picture = pictures.read_at(picture_header(0, 0, pictures.ENCODING_RUNS) + b"next", 0)
    assert (picture.width, picture.height, picture.indices, picture.size) == (0, 0, b"", pictures.HEADER_SIZE)


@pytest.mark.parametrize("blob", [run_picture(5, ROWS), picture_header(3, 2, pictures.ENCODING_RAW) + bytes(6)])
def test_every_truncation_fails(blob):
    pictures.decode(blob)
    for length in range(len(blob)):
        with pytest.raises(PictureError):
            pictures.decode(blob[:length])


@pytest.mark.parametrize(
    ("blob", "message"),
    [
        (run_picture(5, ROWS, magic=b"P801"), "starts with"),
        (run_picture(5, ROWS, reserved=1), "header ends with"),
        (picture_header(2, 2, 1) + bytes(4), "encoding 1"),
        (picture_header(2, 2, 3) + bytes(4), "encoding 3"),
        (picture_header(0, 2, 0), "has no pixels"),
        (run_picture(5, ROWS) + b"x", "payload has"),
        (run_picture(5, ROWS, offset_change=1), "row 2 starts at"),
        (run_picture(5, ROWS, size_change=-1), "cut off"),
        (run_picture(5, ROWS, size_change=1) + b"x", "run data ends at"),
        (run_picture(4, [b"\x85\x01"]), "row holds 5"),
        (run_picture(4, [b"\x00\x84\x01"]), "no pixels"),
        (run_picture(4, [b"\x80\x01\x84\x01"]), "no pixels"),
    ],
)
def test_malformed_pictures_fail(blob, message):
    with pytest.raises(PictureError, match=message):
        pictures.decode(blob)


def test_palette_reference():
    palette_ids = {500, 703, 3900, 4000, 4020, 5002}
    expected = {501: 500, 707: 703, 713: None, 905: 3900, 910: None, 4006: 4000, 4021: 4020, 5076: None, 600: None}
    assert {resource_id: pictures.palette_id(resource_id, palette_ids) for resource_id in expected} == expected


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    loaded = extract.load(RRF_RETAIL_ROOT)["entries"]
    decoded = {name: entries.decode_container(loaded[name], name) for name in loaded}
    cels = {}
    palettes = {}
    for name, container in decoded.items():
        for resource_id, entry in container.items():
            payload = entry["payload"]
            if entry["kind"] == entries.PALETTE:
                palettes[resource_id] = entries.read_palette(payload)
            if entry["kind"] == entries.PICTURE:
                cels[f"{name}:{resource_id}"] = [pictures.decode(payload)]
            elif entry["kind"] in CEL_KINDS:
                cels[f"{name}:{resource_id}"] = read_cels(payload)
    return {"cels": cels, "palettes": palettes}


def read_cels(payload):
    found = []
    start = payload.find(pictures.MAGIC)
    while start >= 0:
        found.append(pictures.read_at(payload, start))
        start = payload.find(pictures.MAGIC, start + found[-1].size)
    return found


def all_cels(retail):
    return [cel for cels in retail["cels"].values() for cel in cels]


def test_retail_counts(retail):
    cels = all_cels(retail)
    assert len(cels) == CEL_COUNT
    assert all(len(cel.indices) == cel.width * cel.height for cel in cels)
    assert sum(not cel.indices for cel in cels) == EMPTY_COUNT
    assert collections.Counter(cel.encoding for cel in cels) == ENCODING_COUNTS
    transparent_counts = collections.Counter(cel.transparent_index for cel in cels)
    assert transparent_counts.pop(1) == CEL_COUNT - sum(OTHER_TRANSPARENT_COUNTS.values())
    assert transparent_counts == OTHER_TRANSPARENT_COUNTS


def test_retail_palette_references_exist(retail):
    palettes = retail["palettes"]
    references = {pictures.palette_id(int(name.split(":")[1]), palettes) for name in retail["cels"]}
    assert references - {None} <= set(palettes)


def colored(cel, colors, image_module, solid):
    image = image_module.frombytes("P", (cel.width, cel.height), cel.indices)
    image.putpalette([channel for color in colors for channel in color])
    result = image.convert("RGBA")
    if not solid:
        result.putalpha(image_module.frombytes("L", (cel.width, cel.height), cel.alpha()))
    return result


def write_sheet(path, rows, thumbnail_size, columns, colors_of):
    from PIL import Image

    width, height = thumbnail_size
    line_count = (len(rows) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * width, line_count * height), (96, 96, 96))
    for position, (name, _, cel) in enumerate(rows):
        solid = (cel.width, cel.height) == SCREEN_SIZE
        image = colored(cel, colors_of(name), Image, solid)
        image.thumbnail(thumbnail_size)
        sheet.paste(image, (position % columns * width, position // columns * height), image)
    sheet.save(path)


def test_retail_contact_sheets(retail):
    palettes = retail["palettes"]

    def colors_of(name):
        resource_id = pictures.palette_id(int(name.split(":")[1]), palettes)
        return palettes[resource_id if resource_id is not None else 500]

    rows = [
        (name, index, cel) for name, cels in retail["cels"].items() for index, cel in enumerate(cels) if cel.indices
    ]
    rows.sort(key=lambda row: (row[0] != ORIENTATION_PICTURE, int(row[0].split(":")[1]), row[0], row[1]))
    backdrops = [row for row in rows if (row[2].width, row[2].height) == SCREEN_SIZE]
    assert len(backdrops) == FULL_SCREEN_COUNT
    assert backdrops[0][0] == ORIENTATION_PICTURE
    os.makedirs(CATALOG_DIRECTORY, exist_ok=True)
    write_sheet(os.path.join(CATALOG_DIRECTORY, "backdrops.png"), backdrops, (320, 240), 5, colors_of)
    lines = [f"backdrops.png\t{position}\t{name}" for position, (name, _, _) in enumerate(backdrops)]
    page_size = SHEET_COLUMNS * SHEET_ROWS
    for page, start in enumerate(range(0, len(rows), page_size), start=1):
        page_rows = rows[start : start + page_size]
        file_name = f"pictures_{page:02d}.png"
        write_sheet(os.path.join(CATALOG_DIRECTORY, file_name), page_rows, THUMBNAIL_SIZE, SHEET_COLUMNS, colors_of)
        lines += [
            f"{file_name}\t{position}\t{name}\tcel {index}\t{cel.width}x{cel.height}"
            for position, (name, index, cel) in enumerate(page_rows)
        ]
    with open(os.path.join(CATALOG_DIRECTORY, "pictures.txt"), "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")
