from pipeline.games.rrk import table_readers
from pipeline.games.rrk.table_readers import DataTableError

DINER_LIBRARY = "Path2D"
LEVEL_COUNT = 4
SLOT_COUNT_VA = 0x004ABEA8
SLOT_X_VA = 0x004ABEF8
SHEET_VA = 0x004ABF60
SHEET_KINDS = (
    {"height": 0, "length": 1, "size": 2},
    {"height": 0, "length": 1, "size": 2},
    {"height": 0, "volume": 3, "count": 4},
    {"height": 0, "volume": 3, "count": 4},
)
SET_TABLES = (
    {"height": (0x004ABC70, 5), "length": (0x004ABD00, 5), "size": (0x004ABD30, 5)},
    {"height": (0x004ABC80, 9), "length": (0x004ABD10, 7), "size": (0x004ABD40, 5)},
    {"height": (0x004ABCA8, 12), "volume": (0x004ABD58, 20)},
    {"height": (0x004ABCD8, 8), "volume": (0x004ABDA8, 20)},
)
LEVEL_3_LISTS = ((0x004ABE0C, 4), (0x004ABE10, 6), (0x004ABE18, 4), (0x004ABE1C, 4))
LEVEL_4_SIZES = (8, 4, 2, 2, 1)
LEVEL_4_LIST_VAS = (
    (0x004ABE38, 0x004ABE40, 0x004ABE44, 0x004ABE48, 0x004ABE4C),
    (0x004ABE68, 0x004ABE70, 0x004ABE74, 0x004ABE78, 0x004ABE7C),
    (0x004ABE20, 0x004ABE28, 0x004ABE2C, 0x004ABE30, 0x004ABE34),
    (0x004ABE50, 0x004ABE58, 0x004ABE5C, 0x004ABE60, 0x004ABE64),
)
SIGN_PAIR_VA = 0x004ABF78
SIGN_KINDS = ("height", "length", "size", "volume", "count")
SIGN_SHEET_NAME = "ANI_SIGNS"
EDGE_FRAME_VA = 0x004AC330
EDGE_FRAME_COUNT = 5
LINE_TABLES = {
    "ask_left": (0x004ABFC0, 8),
    "ask_right": (0x004ABFE0, 8),
    "hint_left": (0x004AC000, 8),
    "hint_right": (0x004AC020, 8),
    "volume_ask_right": (0x004AC040, 8),
    "volume_ask_left": (0x004AC060, 8),
    "volume_hint_left": (0x004AC080, 8),
    "volume_hint_right": (0x004AC0A0, 8),
    "fruit_ask_right": (0x004AC0C0, 24),
    "fruit_ask_left": (0x004AC120, 24),
    "fruit_hint_left": (0x004AC180, 24),
    "fruit_hint_right": (0x004AC1E0, 24),
}
REWARD_VA = 0x004AC240
REWARD_ROWS = 12
REWARD_WIDTH = 4


def read_tables(image, loaded):
    return {"diner_lineup": read_diner_lineup(image, loaded)}


def read_ui_strings(image):
    return {}


def read_diner_lineup(image, loaded):
    return {
        "levels": read_levels(image, loaded),
        "signs_sheet": local_id(table_readers.resource_key(loaded, DINER_LIBRARY, SIGN_SHEET_NAME)),
        "sign_pairs": {
            kind: table_readers.read_u32_table(image, SIGN_PAIR_VA + index * 8, 2)
            for index, kind in enumerate(SIGN_KINDS)
        },
        "height_edge_frames": table_readers.read_u32_table(image, EDGE_FRAME_VA, EDGE_FRAME_COUNT),
        "lines": {
            name: [sound_id(image, loaded, pointer) for pointer in table_readers.read_u32_table(image, address, count)]
            for name, (address, count) in LINE_TABLES.items()
        },
        "reward_lines": read_reward_lines(image, loaded),
    }


def read_levels(image, loaded):
    slot_counts = table_readers.read_u32_table(image, SLOT_COUNT_VA, LEVEL_COUNT + 1)[1:]
    slot_x_pointers = table_readers.read_u32_table(image, SLOT_X_VA, LEVEL_COUNT + 1)[1:]
    sheet_pointers = table_readers.read_u32_table(image, SHEET_VA, LEVEL_COUNT + 1)[1:]
    levels = []
    for level_index, slot_count in enumerate(slot_counts):
        levels.append(
            {
                "slot_x": table_readers.read_u32_table(image, slot_x_pointers[level_index], slot_count),
                "sheets": read_sheets(image, loaded, sheet_pointers[level_index], SHEET_KINDS[level_index]),
                "sets": {
                    kind: read_sets(image, address, set_count, slot_count)
                    for kind, (address, set_count) in SET_TABLES[level_index].items()
                },
                "fruit_lists": read_fruit_lists(image, level_index + 1, slot_count),
            }
        )
    return levels


def read_sheets(image, loaded, pointer_va, kinds):
    pointers = table_readers.read_u32_table(image, pointer_va, max(kinds.values()) + 1)
    return {
        kind: local_id(table_readers.named_key(image, loaded, DINER_LIBRARY, pointers[index]))
        for kind, index in kinds.items()
    }


def read_frames(image, address, count):
    return [number - 1 for number in table_readers.read_int_table(image, address, count, "b")]


def read_sets(image, address, set_count, width):
    frames = read_frames(image, address, set_count * width)
    return [frames[start : start + width] for start in range(0, len(frames), width)]


def read_fruit_lists(image, level, slot_count):
    if level < 3:
        return []
    if level == 3:
        rows = [LEVEL_3_LISTS]
    else:
        rows = [tuple(zip(addresses, LEVEL_4_SIZES)) for addresses in LEVEL_4_LIST_VAS]
    return [[read_frames(image, address, size) for address, size in row[:slot_count]] for row in rows]


def sound_id(image, loaded, pointer):
    if not pointer or not image.read_c_string(table_readers.require_section(image, pointer, table_readers.DATA_SECTION)):
        return 0
    return local_id(table_readers.named_key(image, loaded, DINER_LIBRARY, pointer))


def local_id(key):
    library_name, _, resource_id = key.partition(":")
    if library_name != DINER_LIBRARY:
        raise DataTableError(f"{key} is not in {DINER_LIBRARY}")
    return int(resource_id)


def key_of_id(resource_id):
    return f"{DINER_LIBRARY}:{resource_id}"


def read_reward_lines(image, loaded):
    words = table_readers.read_u32_table(image, REWARD_VA, REWARD_ROWS * REWARD_WIDTH)
    rows = []
    for start in range(0, len(words), REWARD_WIDTH):
        has_second, *pointers = words[start : start + REWARD_WIDTH]
        pierre, mattie, pierre_again = [sound_id(image, loaded, pointer) for pointer in pointers]
        if not pierre or not mattie or bool(has_second) != bool(pierre_again):
            raise DataTableError(f"diner_lineup reward row {len(rows) + 1} is malformed")
        rows.append({"pierre": pierre, "mattie": mattie, "pierre_again": pierre_again})
    return rows


def sheet_ids(table):
    return {key for level in table["levels"] for key in level["sheets"].values()} | {table["signs_sheet"]}


def line_ids(table):
    ids = {number for numbers in table["lines"].values() for number in numbers}
    ids |= {number for row in table["reward_lines"] for number in row.values()}
    return ids - {0}


def resource_keys_of(tables):
    table = tables["diner_lineup"]
    return {
        "ANI": {key_of_id(number) for number in sheet_ids(table)},
        "SND": {key_of_id(number) for number in line_ids(table)},
    }


def validate(tables, loaded):
    table = tables["diner_lineup"]
    cel_counts = {
        number: table_readers.animation_descriptor(loaded, key_of_id(number)).header.frame_count
        for number in sheet_ids(table)
    }
    for level_number, level in enumerate(table["levels"], start=1):
        validate_level(level_number, level, cel_counts)
    for kind, pair in table["sign_pairs"].items():
        require_frames(pair, cel_counts[table["signs_sheet"]], f"{kind} sign pair")
    height_cels = min(cel_counts[level["sheets"]["height"]] for level in table["levels"])
    require_frames(table["height_edge_frames"], height_cels, "height edge frames")


def validate_level(level_number, level, cel_counts):
    slot_x = level["slot_x"]
    require(len(slot_x) > 1 and slot_x == sorted(set(slot_x)), f"level {level_number} slots do not run left to right")
    for kind, sets in level["sets"].items():
        for row in sets:
            require_frames(row, cel_counts[level["sheets"][kind]], f"level {level_number} {kind} set")
    for lists in level["fruit_lists"]:
        require(len(lists) == len(slot_x), f"level {level_number} fruit lists do not fill the slots")
        for frames in lists:
            require_frames(frames, cel_counts[level["sheets"]["count"]], f"level {level_number} fruit list")


def require_frames(frames, cel_count, name):
    require(bool(frames) and all(0 <= frame < cel_count for frame in frames), f"diner_lineup {name} is outside its sheet")


def require(condition, message):
    if not condition:
        raise DataTableError(message)
