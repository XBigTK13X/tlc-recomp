import contextlib
import io
import os
import struct

import pytest

from pipeline.games.rrk import data_tables, extract, fingerprint, path_1_tables, shell_tables, table_readers
from pipeline.games.rrk.table_readers import DataTableError
from pipeline.tests.test_rrk_animations import make_descriptor
from pipeline.tlc.pe_image import PeImage

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")

IMAGE_BASE = 0x00400000
SECTIONS = ((b".text", 0x1000, 0x67000), (b".data", 0xA9000, 0xC000))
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


def synthetic_image(overrides=None):
    writes = {address: code for address, code in shell_tables.DIVISOR_CODE.values()}
    writes.update(number_writes({"total": shell_tables.TOTAL_ITEMS}, {"total": 65}))
    writes.update(number_writes(shell_tables.FIRST_LIST_FRAMES, LIST_FRAMES))
    writes.update(number_writes(shell_tables.BONUS_LIST_FRAMES, BONUS_FRAMES))
    writes.update(number_writes(shell_tables.BANNER_FRAMES, BANNERS))
    writes.update(number_writes(shell_tables.LOUDSPEAKER_NUMBERS, SPEAKER))
    writes.update(string_writes())
    writes.update(path_1_writes())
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
    for library_name, entries in (contents or synthetic_contents()).items():
        names = []
        parsed = {}
        for resource_id, (define_name, descriptor) in enumerate(entries.items(), start=1):
            kind, _, name = define_name.partition("_")
            names.append((kind, name, resource_id, name))
            parsed[(kind, resource_id)] = {"name": name, "descriptor": descriptor}
            resources[kind][f"{library_name}:{resource_id}"] = b""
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
    assert synthetic_tables["ui_strings"] == {"progress_print_title": "Report of %s"}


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
    assert list(tables["ui_strings"]) == ["progress_print_title"]
    clock = tables["camp_clock"]
    assert [len(row) for row in clock["stories"]] == [9] * 20
    assert len(clock["hours"]) == 16
    assert len(set(clock["right_clips"]) | set(clock["wrong_clips"])) == 30
    canoe = tables["canoe_match"]
    assert [len(canoe["offsets"][category]["x"]) for category in canoe["offsets"]] == [6, 52, 26, 10, 20]
    assert [len(values) for values in canoe["column_x"].values()] == [10] * 11
    assert [len(canoe[name]) for name in path_1_tables.STRING_VAS] == [11, 18, 14]
    assert [len(canoe[name]) for name in path_1_tables.NUMBER_TABLES] == [12, 9]
