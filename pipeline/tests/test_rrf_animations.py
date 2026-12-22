import collections
import os
import struct

import pytest

from pipeline.games.rrf import animations, entries, extract, pictures
from pipeline.games.rrf.animations import AnimationError, Frame, Loop, Placement

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")
CATALOG_DIRECTORY = os.path.join(REPO_ROOT, "work", "catalog", "rrf")

ANIMATION_COUNT = 368
CHARACTER_COUNT = 56
PART_COUNT = 196
POSE_COUNT = 305
POSE_ANIMATION_COUNT = 524
CEL_COUNT = 5292
SOUND_COUNT = 6
SPRITE_COUNTS = {1: 362, 2: 1, 3: 4, 4: 1}
FRAME_COUNTS = {entries.ANIMATION: 2666, entries.CHARACTER: 2664}
PLACEMENT_COUNTS = {entries.ANIMATION: 2842, entries.CHARACTER: 2664}
LOOP_COUNTS = {0: 6, 4: 1}
TALKER_FRAME_COUNTS = {2: 1, 5: 2, 8: 1, 9: 62, 10: 33}
FALLBACK_PALETTE = 500
THUMBNAIL_SIZE = (160, 120)
SCREEN_SIZE = (640, 480)
SHEET_COLUMNS = 8
SAMPLE_ANIMATION_COUNT = 24

END = struct.pack("<H", 0x7F00)
FRAME_END = struct.pack("<H", 0x7F01)


def place(x_position, y_position, cel, reserved=0):
    return struct.pack("<H4h", 0x7F02, x_position, y_position, cel, reserved)


def cue(sound, reserved=0):
    return struct.pack("<H2h", 0x7F03, sound, reserved)


def loop(target, slot, count):
    return struct.pack("<H3h", 0x7F04, target, slot, count)


def cel(index, transparent_index=1):
    return pictures.HEADER.pack(b"P800", 2, 1, transparent_index, pictures.ENCODING_RAW, 0) + bytes([index, 1])


def sound(samples=b"\x80\x81\x82"):
    return struct.pack("<4sI", b"KWAV", len(samples)) + samples


def animation(script, cels=(), sounds=(), sprites=1, version=(0, 1), offset_change=0, end_change=0, runtime=0):
    items = [*cels, *sounds]
    script_offset = 52 + 8 * len(items)
    offsets = []
    cursor = script_offset + len(script)
    for item in items:
        offsets.append(cursor)
        cursor += len(item)
    if offsets:
        offsets[-1] += offset_change
    header = struct.pack("<4s6I", b"ANG\0", *version, len(cels), len(sounds), sprites, script_offset)
    table = struct.pack(f"<{len(items) + 1}I", *offsets, cursor + end_change)
    runtime_table = struct.pack(f"<{len(items) + 5}I", runtime, *[0] * (len(items) + 4))
    return header + table + runtime_table + script + b"".join(items)


def name(text, junk=b""):
    return (text.encode("ascii") + b"\0" + junk).ljust(64, b"\0")


def chunk(magic, body):
    return struct.pack("<4sII", magic, 0, len(body)) + body


def pose_part(payload):
    return chunk(b"PART", name("cel") + name("cel") + struct.pack("<I", len(payload)) + payload)


def pose(pose_name, payloads):
    return chunk(b"ACTN", bytes(256) + name(pose_name, b"junk") + b"".join(pose_part(payload) for payload in payloads))


def character(parts, poses):
    part_table = b"".join(name(part_name) + bytes(252) + struct.pack("<I", layer) for part_name, layer in parts)
    counts = struct.pack("<I", len(parts)) + part_table + struct.pack("<I", len(poses))
    return chunk(b"CHR\0", bytes(256) + counts + b"".join(poses))


def frames_of(count):
    script = b"".join(place(index, -index, 0) + FRAME_END for index in range(count))
    return animation(script + END, [cel(7)])


FULL_SCRIPT = b"".join(
    (
        place(-5, 20, 0),
        place(30, 40, 1),
        cue(2),
        FRAME_END,
        FRAME_END,
        loop(0, 3, 4),
        place(1, 2, 1),
        FRAME_END,
        END,
    )
)
FULL_ANIMATION = animation(FULL_SCRIPT, [cel(7), cel(9, transparent_index=9)], [sound()], sprites=2)
CHARACTER = character([("Base", 4), ("Talker", 2)], [pose("one", [frames_of(1), b""])])


def test_animation_fields():
    decoded = animations.decode_animation(FULL_ANIMATION)
    assert decoded.sprite_count == 2
    assert [picture.indices for picture in decoded.cels] == [bytes([7, 1]), bytes([9, 1])]
    assert [picture.alpha() for picture in decoded.cels] == [bytes([255, 0]), bytes([0, 255])]
    assert decoded.sounds == (sound(),)
    assert decoded.frames == (
        Frame((Placement(-5, 20, 0), Placement(30, 40, 1)), (0,), None),
        Frame((), (), None),
        Frame((Placement(1, 2, 1),), (), Loop(0, 3, 4)),
    )


def test_still_is_the_first_placement():
    decoded = animations.decode_animation(FULL_ANIMATION)
    assert decoded.still(0) == Placement(-5, 20, 0)
    assert decoded.still(1) is None
    assert decoded.still(-1) is None
    assert decoded.still(3) is None


def test_endless_loop_leaves_its_unreached_frame():
    script = place(0, 0, 0) + FRAME_END + loop(0, 0, 0) + FRAME_END + END
    decoded = animations.decode_animation(animation(script, [cel(7)]))
    assert len(decoded.frames) == 2
    assert decoded.frames[1].loop.is_endless()
    assert not Loop(0, 0, 4).is_endless()


@pytest.mark.parametrize("blob, decode", ((FULL_ANIMATION, "animation"), (CHARACTER, "character")))
def test_every_truncation_fails(blob, decode):
    decoder = getattr(animations, f"decode_{decode}")
    decoder(blob)
    for size in range(len(blob)):
        with pytest.raises(AnimationError):
            decoder(blob[:size])
    with pytest.raises(AnimationError):
        decoder(blob + b"\0")


SHOWN = place(0, 0, 0) + FRAME_END


@pytest.mark.parametrize(
    "blob, message",
    (
        (animation(END, version=(0, 2)), "animation starts"),
        (animation(END, sprites=0), "uses 0 sprites"),
        (animation(END, sprites=33), "uses 33 sprites"),
        (animation(END, end_change=1), "declares"),
        (animation(END, runtime=1), "runtime table"),
        (animation(SHOWN + END, [cel(1)], offset_change=1), "item 0 starts"),
        (animation(struct.pack("<H", 0x7F05) + END), "unknown"),
        (animation(struct.pack("<H", 0) + END), "unknown"),
        (animation(SHOWN + END), "placement of cel 0"),
        (animation(place(0, 0, -1) + FRAME_END + END, [cel(1)]), "placement of cel -1"),
        (animation(place(0, 0, 0, 1) + FRAME_END + END, [cel(1)]), "placement of cel 0, 1"),
        (animation(place(0, 0, 0) + SHOWN + END, [cel(1)]), "more than 1 sprites"),
        (animation(place(0, 0, 0) + END, [cel(1)]), "inside a frame"),
        (animation(cue(0) + FRAME_END + END, [cel(1)], [sound()]), "cue of sound 0"),
        (animation(cue(2) + FRAME_END + END, [cel(1)], [sound()]), "cue of sound 2"),
        (animation(place(0, 0, 0) + loop(0, 0, 0) + FRAME_END + END, [cel(1)]), "start of a frame"),
        (animation(loop(0, 0, 0) + FRAME_END + END), "earlier frame"),
        (animation(SHOWN + loop(3, 0, 0) + FRAME_END + END, [cel(1)]), "earlier frame"),
        (animation(SHOWN + loop(0, 4, 0) + FRAME_END + END, [cel(1)]), "loop slot 4"),
        (animation(SHOWN + loop(0, 0, -1) + FRAME_END + END, [cel(1)]), "count -1"),
        (animation(END, [b"X" + cel(1)[1:]]), "picture starts"),
        (animation(END, [], [b"X" + sound()[1:]]), "sound starts"),
    ),
)
def test_malformed_animations_fail(blob, message):
    with pytest.raises(AnimationError, match=message):
        animations.decode_animation(blob)


def test_character_fields():
    decoded = animations.decode_character(
        character(
            [("Base", 3), ("Talker", 0), ("Eyes", 3)],
            [pose("one", [frames_of(1), frames_of(10), b""]), pose("two", [frames_of(2), b"", frames_of(1)])],
        )
    )
    assert [(part.name, part.layer) for part in decoded.parts] == [("Base", 3), ("Talker", 0), ("Eyes", 3)]
    assert [item.name for item in decoded.poses] == ["one", "two"]
    frame_counts = [[len(item.frames) if item else None for item in found.animations] for found in decoded.poses]
    assert frame_counts == [[1, 10, None], [2, None, 1]]
    assert decoded.draw_order() == [1, 0, 2]
    assert decoded.rest_placements(0) == [(1, Placement(9, -9, 0)), (0, Placement(0, 0, 0))]
    assert decoded.rest_placements(1) == [(0, Placement(0, 0, 0))]


@pytest.mark.parametrize(
    "part_name, frame_count, rest_frame",
    (
        ("Eyes", 1, None),
        ("Eyes", 2, 1),
        ("Eyes2", 4, 1),
        ("Talker", 10, 9),
        ("Talker", 9, 0),
        ("TalkerB", 10, 9),
        ("DownEye", 2, 0),
        ("Base", 10, 0),
    ),
)
def test_rest_frames(part_name, frame_count, rest_frame):
    decoded = animations.decode_animation(frames_of(frame_count))
    assert animations.Part(part_name, 0).rest_frame(decoded) == rest_frame


@pytest.mark.parametrize(
    "blob, message",
    (
        (b"X" + CHARACTER[1:], "character starts"),
        (CHARACTER[:12] + b"\1" + CHARACTER[13:], "character reserved"),
        (CHARACTER.replace(b"ACTN", b"XCTN"), "pose starts"),
        (CHARACTER.replace(b"PART", b"XART"), "pose part starts"),
        (character([("", 0)], []), "part name"),
        (character([("Base", 0)], [pose("one", [b"", b""])]), "pose has"),
    ),
)
def test_malformed_characters_fail(blob, message):
    with pytest.raises(AnimationError, match=message):
        animations.decode_character(blob)


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    loaded = extract.load(RRF_RETAIL_ROOT)["entries"]
    found = {entries.ANIMATION: {}, entries.CHARACTER: {}, entries.PALETTE: {}}
    decoders = {
        entries.ANIMATION: animations.decode_animation,
        entries.CHARACTER: animations.decode_character,
        entries.PALETTE: entries.read_palette,
    }
    for container_name, container in loaded.items():
        for resource_id, entry in entries.decode_container(container, container_name).items():
            if entry["kind"] in decoders:
                key = resource_id if entry["kind"] == entries.PALETTE else f"{container_name}:{resource_id}"
                found[entry["kind"]][key] = decoders[entry["kind"]](entry["payload"])
    return found


def pose_animations(characters):
    return [
        (part, item)
        for found in characters.values()
        for found_pose in found.poses
        for part, item in zip(found.parts, found_pose.animations)
        if item is not None
    ]


def test_retail_counts(retail):
    characters = retail[entries.CHARACTER]
    used_parts = pose_animations(characters)
    sets = {
        entries.ANIMATION: list(retail[entries.ANIMATION].values()),
        entries.CHARACTER: [item for _, item in used_parts],
    }
    everything = sets[entries.ANIMATION] + sets[entries.CHARACTER]
    assert len(sets[entries.ANIMATION]) == ANIMATION_COUNT
    assert len(characters) == CHARACTER_COUNT
    assert sum(len(found.parts) for found in characters.values()) == PART_COUNT
    assert sum(len(found.poses) for found in characters.values()) == POSE_COUNT
    assert len(used_parts) == POSE_ANIMATION_COUNT
    assert sum(len(item.cels) for item in everything) == CEL_COUNT
    assert sum(len(item.sounds) for item in everything) == SOUND_COUNT
    assert collections.Counter(item.sprite_count for item in sets[entries.ANIMATION]) == SPRITE_COUNTS
    for kind, items in sets.items():
        frames = [frame for item in items for frame in item.frames]
        assert len(frames) == FRAME_COUNTS[kind]
        assert sum(len(frame.placements) for frame in frames) == PLACEMENT_COUNTS[kind]
    loops = [frame.loop for item in everything for frame in item.frames if frame.loop]
    assert collections.Counter(found.count for found in loops) == LOOP_COUNTS
    assert all(len(frame.placements) == 1 for item in sets[entries.CHARACTER] for frame in item.frames)
    talkers = collections.Counter(len(item.frames) for part, item in used_parts if part.name == "Talker")
    assert talkers == TALKER_FRAME_COUNTS


def compose(layers, colors, image_module):
    canvas = image_module.new("RGBA", SCREEN_SIZE, (96, 96, 96, 255))
    for picture, placement in layers:
        if not picture.indices:
            continue
        size = (picture.width, picture.height)
        image = image_module.frombytes("P", size, picture.indices)
        image.putpalette([channel for color in colors for channel in color])
        mask = image_module.frombytes("L", size, picture.alpha())
        canvas.paste(image.convert("RGBA"), (placement.x, placement.y), mask)
    return canvas


def write_sheet(file_name, rows, retail):
    from PIL import Image

    width, height = THUMBNAIL_SIZE
    line_count = (len(rows) + SHEET_COLUMNS - 1) // SHEET_COLUMNS
    sheet = Image.new("RGB", (SHEET_COLUMNS * width, line_count * height))
    palettes = retail[entries.PALETTE]
    lines = []
    for position, (key, label, layers) in enumerate(rows):
        palette_id = pictures.palette_id(int(key.split(":")[1]), palettes)
        colors = palettes[FALLBACK_PALETTE if palette_id is None else palette_id]
        image = compose(layers, colors, Image)
        image.thumbnail(THUMBNAIL_SIZE)
        sheet.paste(image, (position % SHEET_COLUMNS * width, position // SHEET_COLUMNS * height))
        lines.append(f"{file_name}.png\t{position}\t{key}\t{label}")
    os.makedirs(CATALOG_DIRECTORY, exist_ok=True)
    sheet.save(os.path.join(CATALOG_DIRECTORY, f"{file_name}.png"))
    with open(os.path.join(CATALOG_DIRECTORY, f"{file_name}.txt"), "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")


def test_retail_contact_sheets(retail):
    pose_rows = []
    for key, found in retail[entries.CHARACTER].items():
        for pose_index, found_pose in enumerate(found.poses):
            layers = [
                (found_pose.animations[part_index].cels[placement.cel], placement)
                for part_index, placement in found.rest_placements(pose_index)
            ]
            pose_rows.append((key, f"pose {pose_index}", layers))
    assert len(pose_rows) == POSE_COUNT
    write_sheet("character_poses", pose_rows, retail)
    moving = [(key, item) for key, item in retail[entries.ANIMATION].items() if len(item.frames) > 1]
    moving.sort(key=lambda row: (-row[1].sprite_count, -len(row[1].sounds), -len(row[1].frames), row[0]))
    frame_rows = []
    for key, item in moving[:SAMPLE_ANIMATION_COUNT]:
        for sample in range(SHEET_COLUMNS):
            frame_index = sample * len(item.frames) // SHEET_COLUMNS
            placements = reversed(item.frames[frame_index].placements)
            layers = [(item.cels[placement.cel], placement) for placement in placements]
            frame_rows.append((key, f"frame {frame_index}", layers))
    write_sheet("animation_frames", frame_rows, retail)
