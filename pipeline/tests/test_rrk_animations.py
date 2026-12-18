import collections
import os
import struct

import pytest

from pipeline.games.rrk import animations, extract, graphics
from pipeline.games.rrk.animations import AnimationFormatError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
CATALOG_DIRECTORY = os.path.join(REPO_ROOT, "work", "catalog", "rrk")
ANIMATION_COUNT = 625
CURSOR_COUNT = 11
FRAME_COUNT = 12010
RAW_FRAME_COUNT = 114
IGNORED_PLACEMENT_COUNT = 90
SEQUENCE_COUNT = 1569
EVENT_COUNTS = {animations.EVENT_SOUND: 349, animations.EVENT_POST: 6, animations.EVENT_DELAY: 69}
FLIP_COUNT = 9
LOOPING_COUNT = 36
DISTINCT_PALETTES = 47


def pack_string(text):
    raw = text.encode("latin-1")
    if len(raw) < 0xFF:
        return bytes([len(raw)]) + raw
    return b"\xff" + struct.pack("<H", len(raw)) + raw


def make_descriptor(frame_count, sequences, kind=1, anchor=0, width=4, height=2, depth=8, frame_time=125, loop=0, rewind=1, name="Anim"):
    fields = [frame_count, len(sequences), 1, 0, anchor, 0, 0, 0, 0, width, height, depth, frame_time, loop, rewind, 0]
    data = struct.pack("<II", 0x10001, kind) + struct.pack("<16i", *fields)
    data += pack_string(name) + pack_string("")
    for sequence_name, mode, placements, events in sequences:
        data += pack_string(sequence_name) + struct.pack("<iii", len(placements), len(events), mode)
        for placement in placements:
            data += struct.pack("<5i", *placement)
        for frame, kind_value, event_name, value in events:
            data += struct.pack("<ii", frame, kind_value) + pack_string(event_name) + struct.pack("<i", value)
    return data


def encode_rle8_rows(rows):
    stride = (len(rows[0]) + 3) & ~3
    data = bytearray()
    for row in rows:
        padded = bytes(row) + bytes(stride - len(row))
        position = 0
        while position < len(padded):
            run = 1
            while position + run < len(padded) and padded[position + run] == padded[position] and run < 255:
                run += 1
            data += bytes([run, padded[position]])
            position += run
        data += b"\x00\x00"
    data += b"\x00\x01"
    return bytes(data)


def encode_raw_rows(rows):
    stride = (len(rows[0]) + 3) & ~3
    return b"".join(bytes(row) + bytes(stride - len(row)) for row in rows)


def make_taf(frames, palette=None):
    palette = palette if palette is not None else bytes(range(256)) * 3
    blob = graphics.TAF_MAGIC + struct.pack("<HI", 1, len(frames)) + palette
    for rows, compression in frames:
        payload = encode_rle8_rows(rows) if compression else encode_raw_rows(rows)
        blob += struct.pack("<HIIII", 1, len(rows[0]), len(rows), len(payload), compression) + payload
    return blob


FRAME_A = [bytes([1, 1, 2, 3]), bytes([4, 5, 6, 7])]
FRAME_B = [bytes([9, 9, 9]), bytes([8, 7, 6]), bytes([1, 2, 3])]
FRAME_C = [bytes([5, 5, 5, 5, 5])]
SEQUENCES = [
    ("Idle", 0, [(0, 10, 20, 0, 0), (1, 11, 21, 3, -1)], []),
    ("Hop", 4, [(2, -5, 6, 0, 0)], [(0, 0, "SND_HOP", 0), (0, 1, "", 77), (0, 2, "", 1500)]),
    ("Slide", 1, [(1, 1, 1, 0, 0)], []),
]


def make_animation(compressions=(1, 0, 1), sequences=SEQUENCES, **kwargs):
    frames = list(zip((FRAME_A, FRAME_B, FRAME_C), compressions))
    return make_taf(frames), make_descriptor(3, sequences, **kwargs)


def test_synthetic_animation_round_trips_every_field():
    blob, descriptor = make_animation(anchor=3, loop=1, rewind=0, frame_time=100)
    animation = animations.parse(blob, descriptor, animations.KIND_ANIMATION)
    header = animation.descriptor.header
    assert (header.frame_count, header.sequence_count, header.anchor) == (3, 3, 3)
    assert (header.width, header.height, header.depth, header.frame_time) == (4, 2, 8, 100)
    assert (header.loop, header.rewind) == (1, 0)
    assert [frame.pixels for frame in animation.frames] == [b"".join(FRAME_A), b"".join(FRAME_B), b"".join(FRAME_C)]
    assert [(frame.width, frame.height, frame.compression) for frame in animation.frames] == [(4, 2, 1), (3, 3, 0), (5, 1, 1)]
    idle, hop, slide = animation.descriptor.sequences
    assert (idle.name, idle.mode) == ("Idle", animations.MODE_ABSOLUTE)
    second = idle.placements[1]
    assert (second.frame_index, second.x, second.y, second.extra_delay, second.flip) == (1, 11, 21, 3, animations.FLIP_TOGGLE)
    assert hop.mode == animations.MODE_ORIGIN_OFFSET
    assert hop.placements[0].x == -5
    assert [(event.frame, event.kind, event.name, event.value) for event in hop.events] == [
        (0, animations.EVENT_SOUND, "SND_HOP", 0),
        (0, animations.EVENT_POST, "", 77),
        (0, animations.EVENT_DELAY, "", 1500),
    ]
    assert slide.mode == animations.MODE_RELATIVE
    assert animation.descriptor.name == "Anim"
    assert animation.descriptor.alias == ""


def test_long_strings_use_the_extended_length_forms():
    name = "N" * 300
    blob, descriptor = make_animation(sequences=[(name, 0, [(0, 0, 0, 0, 0)], [])], name="X" * 255)
    animation = animations.parse(blob, descriptor, animations.KIND_ANIMATION)
    assert animation.descriptor.sequences[0].name == name
    assert animation.descriptor.name == "X" * 255


def test_cursor_kind_and_hot_spot_sequence():
    blob = make_taf([(FRAME_A, 1)])
    descriptor = make_descriptor(1, [("HotSpot", 0, [(0, 7, 3, 0, 0)], [])], kind=animations.KIND_CURSOR)
    cursor = animations.parse(blob, descriptor, animations.KIND_CURSOR)
    hot_spot = cursor.descriptor.sequences[0]
    assert (hot_spot.name, hot_spot.placements[0].x, hot_spot.placements[0].y) == ("HotSpot", 7, 3)
    with pytest.raises(AnimationFormatError):
        animations.parse(blob, descriptor, animations.KIND_ANIMATION)


def test_out_of_range_placements_are_listed_not_rejected():
    sequences = [("Idle", 0, [(0, 0, 0, 0, 0), (3, 0, 0, 0, 0), (-1, 0, 0, 0, 0)], [])]
    blob, descriptor = make_animation(sequences=sequences)
    animation = animations.parse(blob, descriptor, animations.KIND_ANIMATION)
    assert animation.ignored_placements() == [("Idle", 1, 3), ("Idle", 2, -1)]


def test_uninitialized_sequence_record_is_skipped_only_when_listed():
    blob = make_taf([(FRAME_A, 1)])
    descriptor = make_descriptor(1, [], kind=animations.KIND_CURSOR) + bytes([0x20]) + b"\xcd" * 36 + bytes(4) + b"\xcd" * 4
    cursor = animations.parse(blob, descriptor, animations.KIND_CURSOR, uninitialized=True)
    assert cursor.descriptor.sequences == []


def test_trailing_descriptor_bytes_must_match_the_listed_count():
    blob, descriptor = make_animation()
    animation = animations.parse(blob, descriptor + bytes(6), animations.KIND_ANIMATION, trailing=6)
    assert len(animation.frames) == 3
    with pytest.raises(AnimationFormatError):
        animations.parse(blob, descriptor + bytes(6), animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        animations.parse(blob, descriptor + bytes(5), animations.KIND_ANIMATION, trailing=6)


def test_descriptor_failures():
    blob, descriptor = make_animation()
    parse = animations.parse
    with pytest.raises(AnimationFormatError):
        parse(blob, None, animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, descriptor[:20], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, descriptor[:-1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, struct.pack("<I", 0x20001) + descriptor[4:], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(depth=4)[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(anchor=5)[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(loop=2)[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(sequences=[("Idle", 2, [], [])])[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(sequences=[("Idle", 0, [], [(0, 3, "", 0)])])[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_animation(sequences=[("Idle", 0, [(0, 0, 0, 0, 2)], [])])[1], animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        parse(blob, make_descriptor(2, SEQUENCES), animations.KIND_ANIMATION)


def test_stream_failures():
    blob, descriptor = make_animation()
    with pytest.raises(AnimationFormatError):
        animations.parse(blob[:-1], descriptor, animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        animations.parse(blob + b"\x00", descriptor, animations.KIND_ANIMATION)
    with pytest.raises(AnimationFormatError):
        animations.parse(b"XX" + blob[2:], descriptor, animations.KIND_ANIMATION)
    first_frame = graphics.HEADER_SIZE + graphics.PALETTE_BYTES
    bad_planes = blob[:first_frame] + struct.pack("<H", 2) + blob[first_frame + 2 :]
    with pytest.raises(AnimationFormatError):
        animations.parse(bad_planes, descriptor, animations.KIND_ANIMATION)
    compression_offset = first_frame + 14
    bad_compression = blob[:compression_offset] + struct.pack("<I", 2) + blob[compression_offset + 4 :]
    with pytest.raises(AnimationFormatError):
        animations.parse(bad_compression, descriptor, animations.KIND_ANIMATION)


def test_raw_frame_must_fill_its_stride():
    blob = make_taf([(FRAME_B, 0)])
    size_offset = graphics.HEADER_SIZE + graphics.PALETTE_BYTES + 10
    shortened = blob[:size_offset] + struct.pack("<I", 11) + blob[size_offset + 4 : -1]
    with pytest.raises(AnimationFormatError):
        animations.parse_taf(shortened)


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
    with pytest.raises(AnimationFormatError):
        animations.decode_frame_rle8(data, 8, 1)


def test_rle_rows_may_use_the_padding_up_to_the_stride():
    data = bytes([4, 7]) + b"\x00\x00" + bytes([4, 8]) + b"\x00\x01"
    padded, stride = animations.decode_frame_rle8(data, 3, 2)
    assert stride == 4
    assert padded == bytes([7] * 4 + [8] * 4)


@pytest.fixture(scope="module")
def rrk_animations():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    return animations.decode_all(extract.load(RRK_RETAIL_ROOT))


def test_retail_counts(rrk_animations):
    kinds = collections.Counter(name.split(":")[0] for name in rrk_animations)
    assert kinds == {"ANI": ANIMATION_COUNT, "CUR": CURSOR_COUNT}
    frames = [frame for animation in rrk_animations.values() for frame in animation.frames]
    assert len(frames) == FRAME_COUNT
    assert sum(1 for frame in frames if frame.compression == animations.COMPRESSION_RAW) == RAW_FRAME_COUNT
    for frame in frames:
        assert len(frame.pixels) == frame.width * frame.height


def test_retail_sequence_and_event_counts(rrk_animations):
    sequences = [sequence for animation in rrk_animations.values() for sequence in animation.descriptor.sequences]
    assert len(sequences) == SEQUENCE_COUNT
    events = collections.Counter(event.kind for sequence in sequences for event in sequence.events)
    assert events == EVENT_COUNTS
    flips = sum(1 for sequence in sequences for placement in sequence.placements if placement.flip)
    assert flips == FLIP_COUNT
    assert sum(animation.descriptor.header.loop for animation in rrk_animations.values()) == LOOPING_COUNT


def test_retail_ignored_placements(rrk_animations):
    ignored = sum(len(animation.ignored_placements()) for animation in rrk_animations.values())
    assert ignored == IGNORED_PLACEMENT_COUNT


def test_retail_cursors_have_one_frame_hot_spot_each(rrk_animations):
    cursors = {name: animation for name, animation in rrk_animations.items() if name.startswith("CUR:")}
    unlisted = [name for name, animation in cursors.items() if not animation.descriptor.sequences]
    assert unlisted == ["CUR:Common:250011"]
    for name, animation in cursors.items():
        if animation.descriptor.sequences:
            (sequence,) = animation.descriptor.sequences
            assert sequence.name == "HotSpot"
            assert len(sequence.placements) == 1
            assert len(animation.frames) == 1


def test_retail_frame_times_and_palettes(rrk_animations):
    times = collections.Counter(animation.descriptor.header.frame_time for animation in rrk_animations.values())
    assert times[125] == 575
    assert times[100] == 42
    assert times[105] == 7
    assert len({animation.palette for animation in rrk_animations.values()}) == DISTINCT_PALETTES


def test_retail_transparent_index_is_one(rrk_animations):
    corners = collections.Counter(
        frame.pixels[0] for animation in rrk_animations.values() for frame in animation.frames
    )
    assert corners[1] > 9000
    assert corners[1] > 5 * corners[255]


def test_retail_key_point_picks_each_sprite_transparent_index(rrk_animations):
    indices = {key: animation.transparent_index() for key, animation in rrk_animations.items()}
    assert [indices[f"ANI:Path1B:{number}"] for number in (3, 6, 7, 9)] == [255, 255, 255, 1]
    assert collections.Counter(indices.values())[1] > 480


def test_retail_contact_sheet(rrk_animations):
    from PIL import Image

    names = sorted(rrk_animations)[::25]
    columns = 8
    cell = 96
    rows = (len(names) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * cell, rows * cell), (255, 0, 255))
    for position, name in enumerate(names):
        animation = rrk_animations[name]
        frame = animation.frames[0]
        image = Image.frombytes("P", (frame.width, frame.height), frame.pixels)
        image.putpalette(graphics.runtime_palette(animation.palette))
        image = image.convert("RGB")
        image.thumbnail((cell, cell))
        sheet.paste(image, ((position % columns) * cell, (position // columns) * cell))
    os.makedirs(CATALOG_DIRECTORY, exist_ok=True)
    sheet.save(os.path.join(CATALOG_DIRECTORY, "animations.png"))
    with open(os.path.join(CATALOG_DIRECTORY, "animations.txt"), "w") as handle:
        handle.write("\n".join(f"{position}\t{name}" for position, name in enumerate(names)) + "\n")
