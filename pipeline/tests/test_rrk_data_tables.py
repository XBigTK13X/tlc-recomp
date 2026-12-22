import contextlib
import io
import os
import struct

import pytest

from pipeline.games.rrk import (
    data_tables,
    extract,
    fingerprint,
    path_1_tables,
    path_2_tables,
    path_3_tables,
    path_4_tables,
    path_5_tables,
    shell_tables,
    table_readers,
)
from pipeline.games.rrk.table_readers import DataTableError
from pipeline.tests.test_rrk_animations import make_descriptor
from pipeline.tlc.pe_image import PeImage

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")

IMAGE_BASE = 0x00400000
SECTIONS = ((b".text", 0x1000, 0x67000), (b".data", 0xA9000, 0x14000))
PE_OFFSET = 0x40
OPTIONAL_HEADER_SIZE = 96
FIRST_RAW_POINTER = 0x400
TEXT_VA = 0x00401000
DATA_VA = 0x004B4000

LIST_FRAMES = {"diner_lineup": 13, "number_lumber": 26, "get_your_bearings": 39, "counting_lake": 52}
BONUS_FRAMES = {
    "canoe_match": 65,
    "diner_lineup": 67,
    "number_lumber": 69,
    "get_your_bearings": 71,
    "counting_lake": 73,
}
LIST_FRAME_COUNT = 75
BANNERS = {"canoe_match": 4, "diner_lineup": 3, "number_lumber": 2, "get_your_bearings": 1, "counting_lake": 0}
SPEAKER = {
    "trivia_last": 6,
    "trivia_first": 1,
    "trivia_even_last": 3,
    "trivia_odd_last": 6,
    "trivia_odd_heard": 3,
    "story_even_last": 2,
    "story_odd_last": 5,
    "story_odd_heard": 3,
}
PAGE_COUNTS = {"PageA": 1, "PageB": 3, "PageC": 2, "PageD": 4}


def build_image(writes):
    data = bytearray(FIRST_RAW_POINTER + sum(size for _, _, size in SECTIONS))
    data[0:2] = b"MZ"
    struct.pack_into("<I", data, 0x3C, PE_OFFSET)
    data[PE_OFFSET : PE_OFFSET + 4] = b"PE\x00\x00"
    struct.pack_into("<H", data, PE_OFFSET + 6, len(SECTIONS))
    struct.pack_into("<H", data, PE_OFFSET + 20, OPTIONAL_HEADER_SIZE)
    struct.pack_into("<I", data, PE_OFFSET + 24 + 28, IMAGE_BASE)
    raw_pointer = FIRST_RAW_POINTER
    for index, (name, address, size) in enumerate(SECTIONS):
        entry = PE_OFFSET + 24 + OPTIONAL_HEADER_SIZE + index * 40
        data[entry : entry + 8] = name.ljust(8, b"\x00")
        struct.pack_into("<IIII", data, entry + 8, size, address, size, raw_pointer)
        raw_pointer += size
    image = PeImage(bytes(data))
    for address, payload in writes.items():
        offset = image.file_offset(address, len(payload))
        data[offset : offset + len(payload)] = payload
    return PeImage(bytes(data))


def number_writes(rows, values):
    writes = {}
    for name, (address, opcode, width) in rows.items():
        writes[address] = opcode + struct.pack(table_readers.IMMEDIATE_FORMATS[width], values[name])
    return writes


def string_writes():
    strings = {
        shell_tables.SUPPLY_LIST_VA: "ANI_SUPPLYLIST",
        shell_tables.SUPPLY_COUNTER_VA: "ANI_TALLY",
        shell_tables.CAMPSITE_STAGE_VA: "ANI_STAGE%d%d",
        shell_tables.RIVER_STAGE_VA: "ANI_RIVER%d",
        shell_tables.TRIVIA_SOUND_VA: "SND_FACT%02d",
        shell_tables.STORY_SOUND_VA: "SND_STORY%02d",
        shell_tables.CLOSING_SOUND_VAS[0]: "SND_ENDONE",
        shell_tables.CLOSING_SOUND_VAS[1]: "SND_ENDTWO",
        shell_tables.PROGRESS_BAR_VA: "ANI_BAR",
        shell_tables.BANNER_VA: "ANI_FLAGS",
        shell_tables.SKILLS_CHART_VA: "BCK_SKILLS",
        shell_tables.EDUCATION_ANIMATION_VA: "ANI_BOOK",
        shell_tables.UI_STRING_VAS["progress_print_title"]: "Report of %s",
    }
    cave_addresses = [address for addresses in shell_tables.CAVE_STAGE_VAS for address in addresses]
    strings.update({address: f"ANI_CAVE{index}" for index, address in enumerate(cave_addresses)})
    for index, (intro_address, level_address) in enumerate(shell_tables.REPORT_TEXT_VAS.values()):
        strings[intro_address] = f"STR_S{index}X0"
        strings[level_address] = f"STR_S{index}X%d"
    strings.update(zip(shell_tables.EDUCATION_SEQUENCE_VAS.values(), PAGE_COUNTS))
    return {address: text.encode("cp1252") + b"\x00" for address, text in strings.items()}


CLOCK_HOURS = [0, 7, 7, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
CLOCK_FEEDBACK = [number for index in range(15) for number in (2 * index + 2, 2 * index + 1)]
CLOCK_STORY = [4, 1, 2, 5, 6, 7, 8, 9, 10]
CARD_STRINGS = {
    "lowercase_set": "abcdefghijk",
    "lookalike_pairs": "abcdefghijklmnopqr",
    "pair_case_set": "ABCDEFGHIJKLMN",
}
REVERSIBLE = [12, 21, 13, 31, 14, 41, 15, 51, 16, 61, 17, 71]
EXCLUDED = list(range(55, 64))


def clock_stories():
    rows = []
    for row_index in range(path_1_tables.STORY_ROWS):
        answers = (4 + row_index % 4 * 3, 5 + row_index % 4 * 3, 6 + row_index % 4 * 3) if row_index else (1, 4, 5)
        others = [(1, 4), (5, 6), (7, 8)]
        row = []
        for answer in answers:
            fillers = [number for pair in others for number in pair if CLOCK_HOURS[number] != CLOCK_HOURS[answer]]
            first = fillers[0]
            second = next(number for number in fillers if CLOCK_HOURS[number] != CLOCK_HOURS[first])
            row += [answer, first, second]
        rows.append(row)
    for set_number in (2, 3):
        rows[set_number][0:3] = [set_number, 4, 5]
    return rows


def words(values):
    return struct.pack(f"<{len(values)}I", *values)


def path_1_writes():
    writes = {
        path_1_tables.STORY_VA: bytes(number for row in clock_stories() for number in row),
        path_1_tables.HOUR_VA: bytes(CLOCK_HOURS),
        path_1_tables.FEEDBACK_VA: bytes(CLOCK_FEEDBACK),
        path_1_tables.FEEDBACK_SOUND_VA: b"SND_HINT%02d\x00",
        path_1_tables.ROW_Y_VA: words([1, 2, 3, 4, 5] * 2),
        path_1_tables.OBJECT_REMAP_VA: words(list(reversed(range(path_1_tables.OBJECT_COUNT)))),
    }
    for index, address in enumerate(path_1_tables.COLUMN_X_VAS.values()):
        writes[address] = words([100 + index] * 5 + [200 + index] * 5)
    for axes in path_1_tables.OFFSET_TABLES.values():
        for address, count in axes.values():
            writes[address] = words(list(range(count)))
    for name, address in path_1_tables.STRING_VAS.items():
        writes[address] = CARD_STRINGS[name].encode("cp1252") + b"\x00"
    for name, values in (("reversible_numbers", REVERSIBLE), ("excluded_numbers", EXCLUDED)):
        writes[path_1_tables.NUMBER_TABLES[name][0]] = struct.pack(f"<{len(values)}h", *values)
    return writes


DINER_SHEETS = ["ANI_TALL", "ANI_LONG", "ANI_BIG", "ANI_FULL", "ANI_FEW", "ANI_MANY", "ANI_SIGNS"]
DINER_CELS = 40
DINER_STRING_VA = 0x004B9000
DINER_POINTER_VA = 0x004BA000
DINER_SLOT_X = [[10, 20, 30], [10, 20, 30, 40], [10, 20, 30, 40], [10, 20, 30, 40, 50]]
DINER_SIGN_PAIRS = [0, 1, 2, 3, 4, 5, 6, 7, 1, 0]
DINER_EDGES = [3, 8, 11, 12, 38]
DINER_SOUNDS = ["SND_ASK", "SND_HINT", "SND_PRAISE"]


def path_2_writes():
    writes = {}
    addresses = {}
    for index, name in enumerate(DINER_SHEETS[:-1] + DINER_SOUNDS):
        addresses[name] = DINER_STRING_VA + index * 16
        writes[addresses[name]] = name.encode("cp1252") + b"\x00"
    empty = DINER_STRING_VA + 0x200
    writes[empty] = b"\x00"
    writes[path_2_tables.SLOT_COUNT_VA] = words([0] + [len(row) for row in DINER_SLOT_X])
    slot_pointers = [DINER_POINTER_VA + level * 0x20 for level in range(4)]
    writes[path_2_tables.SLOT_X_VA] = words([0] + slot_pointers)
    for address, row in zip(slot_pointers, DINER_SLOT_X):
        writes[address] = words(row)
    sheet_pointers = [DINER_POINTER_VA + 0x100 + level * 0x20 for level in range(4)]
    writes[path_2_tables.SHEET_VA] = words([0] + sheet_pointers)
    names = {"height": "ANI_TALL", "length": "ANI_LONG", "size": "ANI_BIG", "volume": "ANI_FULL", "count": "ANI_FEW"}
    for level, (address, kinds) in enumerate(zip(sheet_pointers, path_2_tables.SHEET_KINDS), start=1):
        row = [empty] * 5
        for kind, index in kinds.items():
            row[index] = addresses["ANI_MANY" if kind == "count" and level == 4 else names[kind]]
        writes[address] = words(row)
    for level, tables in enumerate(path_2_tables.SET_TABLES):
        width = len(DINER_SLOT_X[level])
        for address, set_count in tables.values():
            writes[address] = bytes(1 + index % width for index in range(set_count * width))
    for address, size in path_2_tables.LEVEL_3_LISTS:
        writes[address] = bytes(range(1, size + 1))
    for row in path_2_tables.LEVEL_4_LIST_VAS:
        for address, size in zip(row, path_2_tables.LEVEL_4_SIZES):
            writes[address] = bytes(range(1, size + 1))
    writes[path_2_tables.SIGN_PAIR_VA] = words(DINER_SIGN_PAIRS)
    writes[path_2_tables.EDGE_FRAME_VA] = words(DINER_EDGES)
    for address, count in path_2_tables.LINE_TABLES.values():
        writes[address] = words([addresses["SND_ASK"], empty, 0] + [addresses["SND_HINT"]] * (count - 3))
    rows = []
    for row_index in range(path_2_tables.REWARD_ROWS):
        second = addresses["SND_PRAISE"] if row_index == 0 else empty
        rows += [int(row_index == 0), addresses["SND_ASK"], addresses["SND_HINT"], second]
    writes[path_2_tables.REWARD_VA] = words(rows)
    return writes


BRIDGE_ROWS = {"small": [1, 2, 0, 0], "large": [1, 2, 3, 4, 0, 0]}
LUMBER_COUNTS = {"cells": [24, 24, 33, 33], "logs": [3, 2, 3, 4], "turtles": [0, 2, 3, 4], "grass": [0, 0, 3, 4]}
LUMBER_CELLS = [2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14]


def path_3_writes():
    writes = {
        table["address"]: bytes(BRIDGE_ROWS[size] * table["rows"])
        for size, table in path_3_tables.BRIDGE_TABLES.items()
    }
    for name, address in path_3_tables.COUNT_VAS.items():
        writes[address] = bytes(LUMBER_COUNTS[name])
    for level, (address, size) in enumerate(path_3_tables.LAYOUT_TABLES):
        width = sum(LUMBER_COUNTS[kind][level] for kind in path_3_tables.KINDS)
        writes[address] = bytes(LUMBER_CELLS[:width] * (size // width))
    count = path_3_tables.CARRY_DX_COUNT
    writes[path_3_tables.CARRY_DX_VA] = struct.pack(f"<{count}h", *range(-25, count - 25))
    for name, address in path_3_tables.UI_STRING_VAS.items():
        writes[address] = b"T\x00" if "season" in name else b"%s%s\x00"
    return writes


BEARINGS_KINDS = [(0, "n"), (0, "n"), (0, "n"), (1, "u")]


def path_4_writes():
    writes = {}
    for table in path_4_tables.LEVEL_TABLES:
        records = bytearray()
        for number in range(1, table["cells"] + 1):
            pairs = [] if number in table["empty_cells"] else [1, 2]
            records += bytes([number, len(pairs) // 2, *pairs])
        writes[table["address"]] = bytes(records)
    kinds = BEARINGS_KINDS + [(0, "n")] * (path_4_tables.CLUE_KIND_COUNT - len(BEARINGS_KINDS))
    writes[path_4_tables.CLUE_KIND_VA] = b"".join(bytes([kind, ord(letter)]) for kind, letter in kinds)
    for name, address in path_4_tables.UI_STRING_VAS.items():
        writes[address] = b"%sT\x00" if name == "paint_print_title" else b"P\x00"
    return writes


LIBRARY_STRING_VA = 0x004B6000
LIBRARY_POINTER_VA = 0x004B7000
LIBRARY_CUE_VA = 0x004B8000
LIBRARY_TOKENS = ["ABLE", "BAKER", "CARL", "DOG"]
LIBRARY_PRONOUNS = ["ONE", "ONE", "TWO", "TWO"]
LIBRARY_PLACES = ["Hill", "Dale", "Cove", "Glen"]
LIBRARY_FORMATS = {"by_line": "by %s", "print_title": "%s book", "page_line": "P %d", "job_line": "Job %d"}
LIBRARY_STRING_FORMATS = ["STR_%s_0", "STR_%s_0%c", "STR_%s_%s_0", "STR_%s_%s_0%c", "STR_%s_%s_1", "STR_%s_%s_1%c"]
LIBRARY_POINTER_TABLES = (
    path_5_tables.CHARACTER_NAME_CLIP_VA,
    path_5_tables.PLACE_QUESTION_VA,
    path_5_tables.PLACE_NAME_CLIP_VA,
    path_5_tables.WEATHER_NAME_CLIP_VA,
    path_5_tables.ANIMAL_NAME_CLIP_VA,
    path_5_tables.ACTION_QUESTION_VA,
    path_5_tables.ACTION_NAME_CLIP_VA,
)
LIBRARY_POINTER_COUNTS = (4, 4, 4, 3, 12, 4, 12)
LIBRARY_SOUND_COUNT = sum(LIBRARY_POINTER_COUNTS) + sum(count for _, count in path_5_tables.CLIP_TABLES.values())
LIBRARY_SOUNDS = [f"SND_TALE{number:03d}" for number in range(1, LIBRARY_SOUND_COUNT + 1)]
QUESTION_WORDS = 3
COMPLETED_WORDS = 4


def library_strings():
    places = [(token, place.upper()) for token in LIBRARY_TOKENS for place in LIBRARY_PLACES]
    questions = [f"STR_{token}_0" for token in (*LIBRARY_TOKENS, "ONE", "TWO")]
    completed = [f"STR_{token}_0{letter}" for token in LIBRARY_TOKENS for letter in "ABCD"]
    completed += [f"STR_{pronoun}_0{letter}" for pronoun in ("ONE", "TWO") for letter in "ABC"]
    for token, place in places:
        questions += [f"STR_{token}_{place}_0", f"STR_{token}_{place}_1"]
        completed += [f"STR_{token}_{place}_{page}{letter}" for page in "01" for letter in "ABC"]
    payloads = {name: b"one two three a _____" for name in questions}
    payloads.update({name: b"one two three four." for name in completed})
    payloads["STR_THEEND"] = b"Fin"
    return payloads


def path_5_writes():
    writes = turtle_gate_writes()
    writes.update(library_writes())
    writes.update(library_cue_writes())
    return writes


def turtle_gate_writes():
    header = []
    for letter in range(path_5_tables.LETTER_COUNT):
        pictures = [letter] if letter < 22 else [2 * letter - 22, 2 * letter - 21] if letter < 26 else []
        address = LIBRARY_POINTER_VA + 0x800 + letter * 8
        header += [len(pictures), address]
    writes = {path_5_tables.PICTURE_LISTS_VA: words(header)}
    for letter in range(path_5_tables.LETTER_COUNT):
        pictures = header[2 * letter]
        first = letter if letter < 22 else 2 * letter - 22
        writes[header[2 * letter + 1]] = words(range(first, first + pictures))
    flags_va = LIBRARY_POINTER_VA + 0xA00
    writes[flags_va] = words([int(letter in (1, 4)) for letter in range(26)])
    writes[path_5_tables.EXCLUDED_LISTS_VA] = words([flags_va] + [0] * 25)
    writes[path_5_tables.LETTER_CELS_VA] = words([letter % 15 for letter in range(26)])
    return writes


def library_writes():
    writes = {}
    addresses = {}
    named = [*LIBRARY_TOKENS, "ONE", "TWO", *LIBRARY_PLACES, *LIBRARY_SOUNDS]
    for index, name in enumerate(named):
        addresses[name] = LIBRARY_STRING_VA + index * 16
        writes[addresses[name]] = name.encode("cp1252") + b"\x00"
    string_tables = (
        (path_5_tables.TOKEN_VA, LIBRARY_TOKENS),
        (path_5_tables.PRONOUN_VA, LIBRARY_PRONOUNS),
        (path_5_tables.PLACE_NAME_VA, LIBRARY_PLACES),
    )
    for address, names in string_tables:
        writes[address] = words([addresses[name] for name in names])
    sounds = iter(LIBRARY_SOUNDS)
    pointer_tables = [*zip(LIBRARY_POINTER_TABLES, LIBRARY_POINTER_COUNTS), *path_5_tables.CLIP_TABLES.values()]
    for address, count in pointer_tables:
        writes[address] = words([addresses[next(sounds)] for _ in range(count)])
    page_vas = path_5_tables.PAGE_STRING_VAS
    format_vas = [page_vas[0]["question"], page_vas[0]["completed"], page_vas[2]["question"]]
    format_vas += [page_vas[2]["completed"], page_vas[3]["question"], page_vas[3]["completed"]]
    strings = dict(zip(format_vas, LIBRARY_STRING_FORMATS))
    strings[path_5_tables.THE_END_VA] = "STR_THEEND"
    strings.update({path_5_tables.FORMAT_VAS[name]: text for name, text in LIBRARY_FORMATS.items()})
    writes.update({address: text.encode("cp1252") + b"\x00" for address, text in strings.items()})
    return writes


def library_cue_writes():
    question_va, completed_va = LIBRARY_CUE_VA, LIBRARY_CUE_VA + 0x40
    writes = {question_va: words([3, 100, 200, 300]), completed_va: words([4, 10, 20, 30, 40])}
    pointers = {
        name: question_va if name.endswith("_question") else completed_va for name in path_5_tables.CUE_SLOTS
    }
    for name, (base, count) in path_5_tables.CUE_SLOTS.items():
        writes[base] = words([pointers[name]] * count)
    first_slot = path_5_tables.CUE_SLOTS["weather_question"][0]
    writes[first_slot + 4] = words([0, 0, 0])
    first_code = (
        b"\xa1" + words([first_slot])
        + b"\x8b\x0d" + words([first_slot])
        + b"\xa3" + words([first_slot + 4])
        + b"\x89\x0d" + words([first_slot + 8])
        + b"\xc3"
    )
    second_code = b"\xc7\x05" + words([first_slot + 12, question_va]) + b"\xc3"
    for (start, _), code in zip(path_5_tables.CUE_FILL_CODE, (first_code, second_code)):
        writes[start] = code
    return writes


def synthetic_image(overrides=None):
    writes = {address: code for address, code in shell_tables.DIVISOR_CODE.values()}
    writes.update(number_writes({"total": shell_tables.TOTAL_ITEMS}, {"total": 65}))
    writes.update(number_writes(shell_tables.FIRST_LIST_FRAMES, LIST_FRAMES))
    writes.update(number_writes(shell_tables.BONUS_LIST_FRAMES, BONUS_FRAMES))
    writes.update(number_writes(shell_tables.BANNER_FRAMES, BANNERS))
    writes.update(number_writes(shell_tables.LOUDSPEAKER_NUMBERS, SPEAKER))
    writes.update(string_writes())
    writes.update(path_1_writes())
    writes.update(path_2_writes())
    writes.update(path_3_writes())
    writes.update(path_4_writes())
    writes.update(path_5_writes())
    writes.update(overrides or {})
    return build_image(writes)


def animation(frame_count, sequences=()):
    return make_descriptor(frame_count, [(name, 0, [(0, 0, 0, 0, 0)] * count, []) for name, count in sequences])


def synthetic_contents():
    stages = [f"ANI_STAGE{path}{level}" for path in (1, 2, 5) for level in range(1, 5)]
    stages += [f"ANI_RIVER{number}" for number in range(1, 5)] + [f"ANI_CAVE{index}" for index in range(6)]
    speaker = [f"SND_FACT{number:02d}" for number in range(1, 7)] + [f"SND_STORY{number:02d}" for number in range(1, 6)]
    return {
        "Items": {"ANI_SupplyList": animation(LIST_FRAME_COUNT), "ANI_TALLY": animation(5)},
        "mainmenu": {name: animation(1) for name in stages},
        "Common": {name: None for name in speaker},
        "Closing": {"SND_ENDONE": None, "SND_ENDTWO": None},
        "Path1E": {f"SND_HINT{number:02d}": None for number in range(1, 31)},
        "Path2D": {
            **{name: animation(DINER_CELS) for name in DINER_SHEETS},
            **{name: None for name in DINER_SOUNDS},
        },
        "Path4D": {f"SND_BYBCL{number:03d}": None for number in range(1, 4)},
        "Path5E": {name: None for name in [*LIBRARY_SOUNDS, *library_strings()]},
        "Pop": {"ANI_BOOK": animation(10, PAGE_COUNTS.items())},
        "Progress": {
            "ANI_BAR": animation(5),
            "ANI_FLAGS": animation(5),
            "BCK_SKILLS": None,
            **{f"STR_S{site}X{level}": None for site in range(5) for level in range(6)},
        },
    }


def synthetic_loaded(contents=None):
    libraries = {}
    resources = {kind: {} for kind in ("ANI", "BCK", "SND", "STR", "CUR")}
    payloads = library_strings()
    for library_name, entries in (contents or synthetic_contents()).items():
        names = []
        parsed = {}
        for resource_id, (define_name, descriptor) in enumerate(entries.items(), start=1):
            kind, _, name = define_name.partition("_")
            names.append((kind, name, resource_id, name))
            parsed[(kind, resource_id)] = {"name": name, "descriptor": descriptor}
            resources[kind][f"{library_name}:{resource_id}"] = payloads.get(define_name, b"")
        libraries[library_name] = {"names": names, "resources": parsed}
    return {"libraries": libraries, "resources": resources}


@pytest.fixture(scope="module")
def synthetic_tables():
    loaded = synthetic_loaded()
    tables = data_tables.build_tables(synthetic_image(), loaded)
    data_tables.validate_against_resources(tables, loaded)
    return tables


def key_of(loaded, library_name, define_name):
    return table_readers.resource_key(loaded, library_name, define_name)


def test_camp_supplies_rows(synthetic_tables):
    supplies = synthetic_tables["camp_supplies"]
    assert supplies["total"] == 65
    assert [site["site"] for site in supplies["sites"]] == list(shell_tables.SITES)
    assert [site["path"] for site in supplies["sites"]] == [1, 2, 3, 4, 5]
    diner = supplies["sites"][1]
    assert diner["empty_list_frame"] == 13
    assert [supply["list_frame"] for supply in diner["supplies"]] == list(range(14, 26))
    assert [supply["level"] for supply in diner["supplies"]] == [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4]
    assert diner["bonus"] == {"missing_list_frame": 67, "earned_list_frame": 68}


def test_campsite_stages_replace_or_accumulate(synthetic_tables):
    loaded = synthetic_loaded()
    sites = {site["site"]: site["campsite_stages"] for site in synthetic_tables["camp_supplies"]["sites"]}
    assert sites["counting_lake"] == [[key_of(loaded, "mainmenu", f"ANI_STAGE5{level}")] for level in range(1, 5)]
    river = [key_of(loaded, "mainmenu", f"ANI_RIVER{number}") for number in range(1, 5)]
    assert sites["number_lumber"] == [river[0:1], river[1:2], river[1:3], river[2:4]]
    cave = [key_of(loaded, "mainmenu", f"ANI_CAVE{index}") for index in range(6)]
    assert sites["get_your_bearings"] == [cave[:3], cave[:4], cave[:5], cave]


def test_loudspeaker_sets(synthetic_tables):
    loaded = synthetic_loaded()
    speaker = synthetic_tables["loudspeaker"]
    assert speaker["trivia"]["sounds"] == [key_of(loaded, "Common", f"SND_FACT{number:02d}") for number in range(1, 7)]
    assert speaker["trivia"]["replay_ranges"] == [{"heard": 0, "last": 3}, {"heard": 3, "last": 6}]
    story = [key_of(loaded, "Common", f"SND_STORY{number:02d}") for number in range(1, 6)]
    assert [story_set["sounds"] for story_set in speaker["story_updates"]["sets"]] == [story[:2], story[3:]]
    assert [story_set["closing_sound"] for story_set in speaker["story_updates"]["sets"]] == [
        key_of(loaded, "Closing", "SND_ENDONE"),
        key_of(loaded, "Closing", "SND_ENDTWO"),
    ]


def test_progress_report_and_education_pages(synthetic_tables):
    loaded = synthetic_loaded()
    report = synthetic_tables["progress_report"]
    assert [site["banner_frame"] for site in report["sites"]] == [4, 3, 2, 1, 0]
    last_site = report["sites"][4]
    assert last_site["introduction_text"] == key_of(loaded, "Progress", "STR_S4X0")
    assert last_site["level_texts"] == [key_of(loaded, "Progress", f"STR_S4X{level}") for level in range(1, 6)]
    assert [topic["page_count"] for topic in synthetic_tables["education_pages"]["topics"]] == [1, 3, 2, 4]
    assert synthetic_tables["ui_strings"]["progress_print_title"] == "Report of %s"


def test_resource_names_prefer_the_activity_library_and_ignore_case():
    loaded = synthetic_loaded({"Pop": {"ANI_Shared": None}, "Common": {"ANI_FILLER": None, "ANI_SHARED": None, "ANI_ONLY": None}})
    assert key_of(loaded, "Pop", "ANI_SHARED") == "Pop:1"
    assert key_of(loaded, "Pop", "ANI_ONLY") == "Common:3"
    with pytest.raises(DataTableError):
        key_of(loaded, "Pop", "SND_SHARED")


def test_shared_readers_check_sections_and_instructions():
    image = build_image({TEXT_VA: b"\x83\xc0\xfe", DATA_VA: struct.pack("<3I", 5, 6, 7) + b"\x00"})
    assert table_readers.read_code_immediate(image, TEXT_VA, b"\x83\xc0", 1) == -2
    assert table_readers.read_u32_table(image, DATA_VA, 3) == [5, 6, 7]
    with pytest.raises(DataTableError):
        table_readers.read_code_immediate(image, TEXT_VA, b"\x83\xc1", 1)
    with pytest.raises(DataTableError):
        table_readers.read_u32_table(image, TEXT_VA, 1)
    with pytest.raises(DataTableError):
        table_readers.require_code(image, DATA_VA, b"\x05")
    with pytest.raises(DataTableError):
        table_readers.read_string(image, DATA_VA + 12)


def test_wrong_name_format_is_rejected():
    image = synthetic_image({shell_tables.TRIVIA_SOUND_VA: b"SND_FACT\x00"})
    with pytest.raises(DataTableError):
        data_tables.build_tables(image, synthetic_loaded())


def test_changed_divisor_code_is_rejected():
    address, code = shell_tables.DIVISOR_CODE["supplies_per_update"]
    with pytest.raises(DataTableError):
        data_tables.build_tables(synthetic_image({address: bytes(len(code))}), synthetic_loaded())


def test_missing_education_sequence_is_rejected():
    contents = synthetic_contents()
    contents["Pop"]["ANI_BOOK"] = animation(10, [("PageA", 1)])
    with pytest.raises(DataTableError):
        data_tables.build_tables(synthetic_image(), synthetic_loaded(contents))


@pytest.mark.parametrize(
    ("kind", "library_name", "define_name"),
    [
        ("ANI", "mainmenu", "ANI_CAVE5"),
        ("SND", "Common", "SND_STORY05"),
        ("STR", "Progress", "STR_S2X3"),
        ("BCK", "Progress", "BCK_SKILLS"),
    ],
)
def test_validation_rejects_a_missing_resource(synthetic_tables, kind, library_name, define_name):
    loaded = synthetic_loaded()
    del loaded["resources"][kind][key_of(loaded, library_name, define_name)]
    with pytest.raises(DataTableError):
        data_tables.validate_against_resources(synthetic_tables, loaded)


def test_validation_rejects_a_wrong_total_and_frame_count():
    loaded = synthetic_loaded()
    image = synthetic_image(number_writes({"total": shell_tables.TOTAL_ITEMS}, {"total": 64}))
    with pytest.raises(DataTableError):
        data_tables.validate_against_resources(data_tables.build_tables(image, loaded), loaded)
    contents = synthetic_contents()
    contents["Items"]["ANI_SupplyList"] = animation(LIST_FRAME_COUNT + 1)
    loaded = synthetic_loaded(contents)
    with pytest.raises(DataTableError):
        data_tables.validate_against_resources(data_tables.build_tables(synthetic_image(), loaded), loaded)


def test_tables_defined_twice_are_rejected():
    with pytest.raises(DataTableError):
        data_tables.merge({"camp_supplies": {}}, {"camp_supplies": {}}, shell_tables)


def test_camp_clock(synthetic_tables):
    loaded = synthetic_loaded()
    clock = synthetic_tables["camp_clock"]
    assert clock["stories"] == clock_stories()
    assert clock["hours"] == CLOCK_HOURS
    assert clock["right_clips"] == [key_of(loaded, "Path1E", f"SND_HINT{number:02d}") for number in range(2, 31, 2)]
    assert clock["wrong_clips"] == [key_of(loaded, "Path1E", f"SND_HINT{number:02d}") for number in range(1, 31, 2)]


def test_canoe_match(synthetic_tables):
    canoe = synthetic_tables["canoe_match"]
    assert canoe["row_y"] == [1, 2, 3, 4, 5] * 2
    assert canoe["column_x"]["shapes_back"] == [101] * 5 + [201] * 5
    assert canoe["offsets"]["words"]["y"] == list(range(26))
    assert canoe["object_remap"][:2] == [19, 18]
    assert {name: canoe[name] for name in CARD_STRINGS} == CARD_STRINGS
    assert canoe["reversible_numbers"] == REVERSIBLE
    assert canoe["excluded_numbers"] == EXCLUDED


@pytest.mark.parametrize(
    ("address", "payload"),
    [
        (path_1_tables.HOUR_VA, bytes([0, 8]) + bytes(CLOCK_HOURS[2:])),
        (path_1_tables.STORY_VA, bytes([1, 2, 3])),
        (path_1_tables.STORY_VA, bytes([16])),
        (path_1_tables.ROW_Y_VA, struct.pack("<I", 9)),
        (path_1_tables.COLUMN_X_VAS["words"], struct.pack("<I", 9)),
        (path_1_tables.OBJECT_REMAP_VA, struct.pack("<I", 0)),
        (path_1_tables.STRING_VAS["lowercase_set"], b"abc\x00"),
        (path_1_tables.STRING_VAS["lookalike_pairs"], b"aa"),
        (path_1_tables.NUMBER_TABLES["reversible_numbers"][0], struct.pack("<h", 19)),
        (path_1_tables.NUMBER_TABLES["excluded_numbers"][0], struct.pack("<h", 12)),
    ],
)
def test_validation_rejects_a_bad_path_1_table(address, payload):
    loaded = synthetic_loaded()
    tables = data_tables.build_tables(synthetic_image({address: payload}), loaded)
    with pytest.raises(DataTableError):
        data_tables.validate_against_resources(tables, loaded)


def test_diner_lineup(synthetic_tables):
    loaded = synthetic_loaded()
    diner = synthetic_tables["diner_lineup"]
    ask, hint, praise = (int(key_of(loaded, "Path2D", name).split(":")[1]) for name in DINER_SOUNDS)
    assert [level["slot_x"] for level in diner["levels"]] == DINER_SLOT_X
    assert diner["levels"][0]["sets"]["height"] == [[0, 1, 2]] * 5
    assert [sorted(level["sets"]) for level in diner["levels"]] == [sorted(tables) for tables in path_2_tables.SET_TABLES]
    assert diner["levels"][3]["sheets"]["count"] == int(key_of(loaded, "Path2D", "ANI_MANY").split(":")[1])
    assert [len(level["fruit_lists"]) for level in diner["levels"]] == [0, 0, 1, 4]
    assert diner["levels"][2]["fruit_lists"][0][1] == list(range(6))
    assert diner["sign_pairs"]["count"] == [1, 0]
    assert diner["height_edge_frames"] == DINER_EDGES
    assert diner["lines"]["fruit_ask_left"] == [ask, 0, 0] + [hint] * 21
    assert diner["reward_lines"][0] == {"pierre": ask, "mattie": hint, "pierre_again": praise}
    assert diner["reward_lines"][1]["pierre_again"] == 0


@pytest.mark.parametrize(
    ("address", "payload"),
    [
        (path_2_tables.SET_TABLES[0]["height"][0], bytes([0])),
        (path_2_tables.SET_TABLES[3]["volume"][0], bytes([DINER_CELS + 1])),
        (path_2_tables.LEVEL_3_LISTS[1][0], bytes([0])),
        (path_2_tables.SIGN_PAIR_VA, struct.pack("<I", DINER_CELS)),
        (path_2_tables.EDGE_FRAME_VA, struct.pack("<I", DINER_CELS)),
        (path_2_tables.SLOT_COUNT_VA + 4, struct.pack("<I", 1)),
    ],
)
def test_validation_rejects_a_bad_path_2_table(address, payload):
    loaded = synthetic_loaded()
    with pytest.raises(DataTableError):
        tables = data_tables.build_tables(synthetic_image({address: payload}), loaded)
        data_tables.validate_against_resources(tables, loaded)


def test_reward_row_flag_must_match_its_second_line():
    image = synthetic_image({path_2_tables.REWARD_VA: struct.pack("<I", 0)})
    with pytest.raises(DataTableError):
        data_tables.build_tables(image, synthetic_loaded())


def test_bridge_layouts(synthetic_tables):
    layouts = synthetic_tables["bridge_layouts"]
    assert layouts["small"] == [BRIDGE_ROWS["small"]] * 43
    assert layouts["large"] == [BRIDGE_ROWS["large"]] * 80


def test_number_lumber(synthetic_tables):
    table = synthetic_tables["number_lumber"]
    assert [len(level["layouts"]) for level in table["levels"]] == [13, 14, 18, 18]
    assert table["levels"][2]["layouts"][-1] == {"logs": [2, 3, 4], "turtles": [5, 6, 7], "grass": [9, 10, 11]}
    assert table["carry_dx"] == list(range(-25, 26))


def test_scrapbook_strings(synthetic_tables):
    assert set(path_3_tables.UI_STRING_VAS) <= set(synthetic_tables["ui_strings"])


@pytest.mark.parametrize(
    "address, payload",
    [
        (path_3_tables.BRIDGE_TABLES["small"]["address"], bytes([10])),
        (path_3_tables.BRIDGE_TABLES["small"]["address"] + 1, bytes([1])),
        (path_3_tables.BRIDGE_TABLES["large"]["address"], bytes([0])),
        (path_3_tables.LAYOUT_TABLES[0][0], bytes([8])),
        (path_3_tables.LAYOUT_TABLES[0][0], bytes([25])),
        (path_3_tables.LAYOUT_TABLES[1][0] + 1, bytes([2])),
        (path_3_tables.COUNT_VAS["logs"], bytes([2])),
    ],
)
def test_validation_rejects_a_bad_path_3_table(address, payload):
    loaded = synthetic_loaded()
    with pytest.raises(DataTableError):
        tables = data_tables.build_tables(synthetic_image({address: payload}), loaded)
        data_tables.validate_against_resources(tables, loaded)


def test_get_your_bearings(synthetic_tables):
    table = synthetic_tables["get_your_bearings"]
    assert [len(level["cells"]) for level in table["levels"]] == [25, 25, 36, 36]
    assert table["levels"][0]["cells"][0] == [[1, 2]]
    assert table["levels"][0]["cells"][6] == []
    assert table["clue_kinds"][3] == [1, "u"]
    assert len(table["clue_kinds"]) == 217
    assert set(path_4_tables.UI_STRING_VAS) <= set(synthetic_tables["ui_strings"])


@pytest.mark.parametrize(
    "address, payload",
    [
        (path_4_tables.LEVEL_TABLES[0]["address"], bytes([2])),
        (path_4_tables.LEVEL_TABLES[0]["address"] + 1, bytes([0])),
        (path_4_tables.LEVEL_TABLES[0]["address"] + 1, bytes([200])),
        (path_4_tables.LEVEL_TABLES[0]["address"] + 2, bytes([3])),
        (path_4_tables.LEVEL_TABLES[0]["address"] + 2, bytes([217])),
        (path_4_tables.LEVEL_TABLES[0]["address"] + 2, bytes([4, 4])),
        (path_4_tables.CLUE_KIND_VA + 1, b"x"),
    ],
)
def test_validation_rejects_a_bad_path_4_table(address, payload):
    loaded = synthetic_loaded()
    with pytest.raises(DataTableError):
        tables = data_tables.build_tables(synthetic_image({address: payload}), loaded)
        data_tables.validate_against_resources(tables, loaded)


def test_turtle_gate(synthetic_tables):
    gate = synthetic_tables["turtle_gate"]
    assert gate["pictures"][0] == [0]
    assert gate["pictures"][22] == [22, 23]
    assert gate["excluded"][0] == [1, 4]
    assert not any(gate["excluded"][1:])
    assert gate["letter_cels"][16] == 1


def test_camp_library(synthetic_tables):
    loaded = synthetic_loaded()
    library = synthetic_tables["camp_library"]
    assert [row["token"] for row in library["characters"]] == LIBRARY_TOKENS
    assert [row["name"] for row in library["places"]] == LIBRARY_PLACES
    assert library["characters"][0]["name_clip"] == key_of(loaded, "Path5E", "SND_TALE001")
    assert [len(row) for row in library["animal_names"]] == [3] * 4
    assert [(len(page["question"]), len(page["completed"])) for page in library["pages"]] == [
        (4, 16),
        (2, 6),
        (16, 48),
        (16, 48),
    ]
    assert library["pages"][1]["completed"][4] == key_of(loaded, "Path5E", "STR_TWO_0B")
    assert library["the_end"] == key_of(loaded, "Path5E", "STR_THEEND")
    assert library["formats"] == LIBRARY_FORMATS
    assert library["cues"]["weather_question"] == [[100, 200, 300]] * 4
    assert library["cues"]["action"] == [[10, 20, 30, 40]] * 48


@pytest.mark.parametrize(
    "address, payload",
    [
        (path_5_tables.LETTER_CELS_VA, struct.pack("<i", 15)),
        (path_5_tables.PICTURE_LISTS_VA, struct.pack("<I", 0)),
        (path_5_tables.CUE_FILL_CODE[0][0], b"\x90"),
        (path_5_tables.CUE_FILL_CODE[1][0], b"\xc3"),
        (LIBRARY_CUE_VA, struct.pack("<I", 2)),
    ],
)
def test_validation_rejects_a_bad_path_5_table(address, payload):
    loaded = synthetic_loaded()
    overrides = {address: payload}
    if address == path_5_tables.CUE_FILL_CODE[1][0]:
        overrides[path_5_tables.CUE_SLOTS["weather_question"][0] + 12] = struct.pack("<I", 0)
    with pytest.raises(table_readers.DataTableError):
        data_tables.validate_against_resources(data_tables.build_tables(synthetic_image(overrides), loaded), loaded)


def test_retail_tables():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    with contextlib.redirect_stdout(io.StringIO()):
        loaded = extract.load(RRK_RETAIL_ROOT)
    executable = loaded["file_bytes"][fingerprint.relative_path(fingerprint.EXECUTABLE)]
    tables = data_tables.extract(executable, loaded)
    supplies = tables["camp_supplies"]
    assert supplies["total"] == 65
    assert [len(site["supplies"]) for site in supplies["sites"]] == [12] * 5
    assert [[len(shown) for shown in site["campsite_stages"]] for site in supplies["sites"]] == [
        [1, 1, 1, 1],
        [1, 1, 1, 1],
        [1, 1, 2, 2],
        [3, 4, 5, 6],
        [1, 1, 1, 1],
    ]
    speaker = tables["loudspeaker"]
    assert len(set(speaker["trivia"]["sounds"])) == 41
    assert [(span["heard"], span["last"]) for span in speaker["trivia"]["replay_ranges"]] == [(0, 20), (20, 41)]
    story_sets = speaker["story_updates"]["sets"]
    assert [len(story_set["sounds"]) for story_set in story_sets] == [11, 11]
    assert not set(story_sets[0]["sounds"]) & set(story_sets[1]["sounds"])
    report_sites = tables["progress_report"]["sites"]
    report_texts = {key for site in report_sites for key in [site["introduction_text"], *site["level_texts"]]}
    assert report_texts == {key for key in loaded["resources"]["STR"] if key.startswith("Progress:")}
    assert [topic["page_count"] for topic in tables["education_pages"]["topics"]] == [1, 6, 2, 4]
    assert list(tables["ui_strings"]) == ["progress_print_title", *path_3_tables.UI_STRING_VAS, *path_4_tables.UI_STRING_VAS]
    clock = tables["camp_clock"]
    assert [len(row) for row in clock["stories"]] == [9] * 20
    assert len(clock["hours"]) == 16
    assert len(set(clock["right_clips"]) | set(clock["wrong_clips"])) == 30
    canoe = tables["canoe_match"]
    assert [len(canoe["offsets"][category]["x"]) for category in canoe["offsets"]] == [6, 52, 26, 10, 20]
    assert [len(values) for values in canoe["column_x"].values()] == [10] * 11
    assert [len(canoe[name]) for name in path_1_tables.STRING_VAS] == [11, 18, 14]
    assert [len(canoe[name]) for name in path_1_tables.NUMBER_TABLES] == [12, 9]
    diner = tables["diner_lineup"]
    levels = diner["levels"]
    assert [len(level["slot_x"]) for level in levels] == [3, 4, 4, 5]
    assert [[len(sets) for sets in level["sets"].values()] for level in levels] == [[5, 5, 5], [9, 7, 5], [12, 20], [8, 20]]
    assert all(len(row) == len(level["slot_x"]) for level in levels for sets in level["sets"].values() for row in sets)
    assert [[len(frames) for frames in row] for row in levels[2]["fruit_lists"]] == [[4, 6, 4, 4]]
    assert [[len(frames) for frames in row] for row in levels[3]["fruit_lists"]] == [[8, 4, 2, 2, 1]] * 4
    assert [len(pair) for pair in diner["sign_pairs"].values()] == [2] * 5
    assert len(diner["height_edge_frames"]) == 5
    assert [len(numbers) for numbers in diner["lines"].values()] == [8] * 8 + [24] * 4
    assert [sum(1 for number in numbers if number) for numbers in diner["lines"].values()] == [7] * 4 + [2] * 4 + [8] * 4
    assert len(diner["reward_lines"]) == 12
    assert sum(1 for row in diner["reward_lines"] if row["pierre_again"]) == 3
    bridges = tables["bridge_layouts"]
    assert [len(rows) for rows in bridges.values()] == [43, 80]
    assert [{len(row) for row in rows} for rows in bridges.values()] == [{4}, {6}]
    missing = [[sum(1 for board in row if board) for row in rows] for rows in bridges.values()]
    assert [(min(counts), max(counts)) for counts in missing] == [(2, 4), (4, 6)]
    lumber = tables["number_lumber"]
    assert [len(level["layouts"]) for level in lumber["levels"]] == [13, 14, 18, 18]
    log_positions = {*range(1, 6), *range(8, 13), *range(17, 22)}
    turtle_positions = {*range(9, 14), *range(17, 23), *range(26, 32)}
    for level in lumber["levels"]:
        for layout in level["layouts"]:
            assert [len(layout[kind]) for kind in path_3_tables.KINDS] == [level[kind] for kind in path_3_tables.KINDS]
            assert all(cell - 1 in log_positions for cell in layout["logs"])
            assert all(cell - 1 in turtle_positions for cell in layout["turtles"])
    assert len(lumber["carry_dx"]) == 51
    bearings = tables["get_your_bearings"]
    cell_levels = [level["cells"] for level in bearings["levels"]]
    assert [len(cells) for cells in cell_levels] == [25, 25, 36, 36]
    assert [sum(len(pairs) for pairs in cells) for cells in cell_levels] == [128, 130, 215, 252]
    assert [{len(pairs) for pairs in cells} for cells in cell_levels] == [{0, 5, 6, 8}, {0, 5, 6, 7}, {5, 6}, {7}]
    assert len(bearings["clue_kinds"]) == 217
    assert max(number for cells in cell_levels for pairs in cells for pair in pairs for number in pair) == 214
    gate = tables["turtle_gate"]
    assert sorted(picture for pictures in gate["pictures"] for picture in pictures) == list(range(30))
    assert [len(gate[name]) for name in ("pictures", "excluded", "letter_cels")] == [26] * 3
    assert sorted(set(gate["letter_cels"])) == list(range(-1, 15))
    library = tables["camp_library"]
    assert [len(rows) for rows in library["cues"].values()] == [4, 4, 16, 4, 16, 12, 48, 48]
    assert [len(library[name]) for name in path_5_tables.CLIP_TABLES] == [16, 2, 6, 16, 48, 48, 2, 2, 2]
    assert len(path_5_tables.string_keys(library)) == 157
    assert len(library["formats"]) == 4
