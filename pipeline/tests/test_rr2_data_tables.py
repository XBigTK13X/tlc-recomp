import os
import struct

import pytest

from pipeline.games.rr2 import data_tables, extract
from pipeline.games.rr2 import resources as rr2_resources
from pipeline.tlc.pe_image import PeImage

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR2_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr2d")
RR2_EXE = os.path.join(RR2_RETAIL_ROOT, "RR2CDWIN", "RR2_32.EXE")

IMAGE_BASE = 0x00400000
DATA_RVA = 0x00040000
DATA_SIZE = 0x5000
RAW_POINTER = 0x200
PE_OFFSET = 0x40
OPTIONAL_HEADER_SIZE = 96


def build_image(writes):
    data = bytearray(RAW_POINTER + DATA_SIZE)
    data[0:2] = b"MZ"
    struct.pack_into("<I", data, 0x3C, PE_OFFSET)
    data[PE_OFFSET:PE_OFFSET + 4] = b"PE\x00\x00"
    struct.pack_into("<H", data, PE_OFFSET + 6, 1)
    struct.pack_into("<H", data, PE_OFFSET + 20, OPTIONAL_HEADER_SIZE)
    struct.pack_into("<I", data, PE_OFFSET + 24 + 28, IMAGE_BASE)
    entry = PE_OFFSET + 24 + OPTIONAL_HEADER_SIZE
    data[entry:entry + 8] = b"DATA\x00\x00\x00\x00"
    struct.pack_into("<IIII", data, entry + 8, DATA_SIZE, DATA_RVA, DATA_SIZE, RAW_POINTER)
    for virtual_address, payload in writes.items():
        offset = RAW_POINTER + virtual_address - IMAGE_BASE - DATA_RVA
        data[offset:offset + len(payload)] = payload
    return PeImage(bytes(data))


def i16s(values):
    return struct.pack(f"<{len(values)}h", *values)


def word_blob(records):
    return b"".join(struct.pack("<h", sound_id) + word.ljust(10, b"\x00") for sound_id, word in records)


def fixed_blob(words, size):
    return b"".join(word.ljust(size, b"\x00") for word in words)


def pascal_blob(count_format, strings):
    return struct.pack(count_format, len(strings)) + b"".join(bytes([len(text)]) + text for text in strings)


def synthetic_image():
    writes = {}
    for index, virtual_address in enumerate(data_tables.WORD_MINE_BLOCKED_WORD_VAS):
        writes[virtual_address] = b"zq" + bytes([97 + index]) + b"\x00"
    for layout in data_tables.WORD_MINE_FAMILY_LEVELS.values():
        count = layout["group_count"]
        writes[layout["word_group_sizes_va"]] = i16s([1] * (count - 1) + [2])
        writes[layout["fragment_group_sizes_va"]] = i16s([1] * count)
    level_count = data_tables.MATCH_LEVEL_COUNT
    step_count = data_tables.MATCH_STEP_COUNT
    writes[data_tables.MATCH_WINDOW_COUNTS_VA] = i16s([1] * level_count * step_count)
    starts = []
    for level in range(level_count):
        starts.extend(level * 10 + step * 2 for step in range(step_count))
    writes[data_tables.MATCH_WINDOW_STARTS_VA] = i16s(starts)
    writes[data_tables.MATCH_STRIDES_VA] = i16s([2] * level_count)
    writes[data_tables.MATCH_SOUND_BASES_VA] = i16s([100 * (level + 1) for level in range(level_count)])
    return build_image(writes)


def synthetic_resources():
    family_sizes = {1: 16 + 1, 2: 11 + 1}
    loaded = {"WMGW": {}, "WMBW": {}, "WMLF": {}, "STRN": {}, "SSTR": {}}
    for level, layout in data_tables.WORD_MINE_FAMILY_LEVELS.items():
        loaded["WMGW"][layout["resource"]] = word_blob([(level * 1000 + ii, b"ab") for ii in range(family_sizes[level])])
        loaded["WMBW"][layout["resource"]] = fixed_blob([b"zq"] * layout["group_count"], 6)
    pattern_count = rr2_resources.LETTER_GROUP_COUNT
    loaded["WMGW"][data_tables.WORD_MINE_PATTERN_RESOURCE] = word_blob([(3000 + ii, b"ab") for ii in range(pattern_count)])
    loaded["WMLF"][data_tables.WORD_MINE_PATTERN_RESOURCE] = fixed_blob([b"abc", b"XXX"] * pattern_count, 8)
    loaded["STRN"][data_tables.WORD_MINE_PAIR_STRINGS] = bytes([4]) + b"".join(bytes([2]) + text for text in [b"ab", b"cd", b"ef", b"gh"])
    for level, key in enumerate(data_tables.VOWEL_POND_LEVEL_RESOURCES):
        loaded["WMGW"][key] = word_blob([(4000 + level, b"ab"), (-1, b"XXX"), (4100 + level, b"cd"), (-1, b"XXX")])
    loaded["WMGW"][data_tables.VOWEL_POND_DEMO_RESOURCE] = word_blob([(4200, b"ab")])
    loaded["SSTR"][data_tables.MATCH_WORDS_RESOURCE] = pascal_blob("<h", [b"ab"] * 39 + [b""])
    loaded["SSTR"]["DANCE:212"] = pascal_blob("<h", [b"Abc0", b"Bcd2"])
    loaded["SSTR"]["DANCE:213"] = pascal_blob("<h", [b"Cde1"])
    loaded["TEXT"] = {key: b"line" for key in data_tables.TITLE_COPYRIGHT_TEXT_KEYS}
    return loaded


def synthetic_sound_keys(tables):
    keys = set()
    for level_name, groups in tables["word_mine_family_words"].items():
        container = data_tables.WORD_MINE_SOUND_CONTAINERS[int(level_name.split("_")[1])]
        keys.update(f"{container}:{record['sound_id']}" for group in groups for record in group)
    keys.update(f"WMSOUND2:{record['sound_id']}" for record in tables["word_mine_patterns"])
    keys.update(f"VPSOUND:{record['sound_id']}" for groups in tables["vowel_pond_word_groups"].values() for group in groups for record in group)
    keys.update(f"VPSOUND:{record['sound_id']}" for record in tables["vowel_pond_demo_words"])
    for level in tables["match_levels"]:
        first, end = data_tables.match_level_span(level)
        keys.update(f"MATCHSND:{level['sound_base'] + index - first}" for index in range(first, end))
    return keys


def test_synthetic_tables_build_and_validate():
    tables = data_tables.build_tables(synthetic_image(), synthetic_resources())
    assert tables["word_mine_compound_pairs"] == [["ab", "cd"], ["ef", "gh"]]
    assert len(tables["word_mine_blocked_words"]) == len(data_tables.WORD_MINE_BLOCKED_WORD_VAS)
    assert [len(group) for group in tables["word_mine_family_words"]["level_1"]] == [1] * 15 + [2]
    assert [len(group) for group in tables["word_mine_family_fragments"]["level_2"]] == [1] * 11
    assert len(tables["word_mine_legal_words"]) == len(tables["word_mine_patterns"])
    assert tables["title_copyright_lines"] == ["line", "line"]
    assert [len(group) for group in tables["vowel_pond_word_groups"]["level_3"]] == [1, 1]
    assert tables["vowel_pond_demo_words"] == [{"sound_id": 4200, "word": "ab"}]
    assert tables["match_levels"][1] == {
        "stride": 2,
        "sound_base": 200,
        "steps": [{"start": 10 + step * 2, "count": 1} for step in range(5)],
    }
    assert data_tables.match_level_span(tables["match_levels"][1]) == (10, 20)
    assert tables["dance_names"]["levels_0_1"] == [{"name": "Abc", "suffix": 0}, {"name": "Bcd", "suffix": 2}]
    data_tables.validate_against_resources(tables, synthetic_sound_keys(tables))


def test_validation_names_missing_sounds():
    tables = data_tables.build_tables(synthetic_image(), synthetic_resources())
    keys = synthetic_sound_keys(tables)
    for missing in ("WMSOUND1:1000", "VPSOUND:4200", "MATCHSND:100"):
        with pytest.raises(data_tables.DataTableError, match=missing):
            data_tables.validate_against_resources(tables, keys - {missing})


def test_empty_match_word_needs_no_sound():
    tables = data_tables.build_tables(synthetic_image(), synthetic_resources())
    keys = synthetic_sound_keys(tables) - {"MATCHSND:409"}
    data_tables.validate_against_resources(tables, keys)


def test_group_sizes_must_cover_the_resource():
    loaded = synthetic_resources()
    loaded["WMGW"]["WM:11002"] = word_blob([(1000, b"ab")] * 5)
    with pytest.raises(data_tables.DataTableError, match="sum"):
        data_tables.build_tables(synthetic_image(), loaded)


def test_legal_word_groups_must_match_patterns():
    loaded = synthetic_resources()
    loaded["WMGW"][data_tables.WORD_MINE_PATTERN_RESOURCE] = word_blob([(3000, b"ab")])
    with pytest.raises(data_tables.DataTableError, match="patterns"):
        data_tables.build_tables(synthetic_image(), loaded)


def test_odd_compound_strings_fail():
    loaded = synthetic_resources()
    loaded["STRN"][data_tables.WORD_MINE_PAIR_STRINGS] = bytes([1, 2]) + b"ab"
    with pytest.raises(data_tables.DataTableError, match="odd"):
        data_tables.build_tables(synthetic_image(), loaded)


def test_bad_dance_suffix_fails():
    loaded = synthetic_resources()
    loaded["SSTR"]["DANCE:213"] = pascal_blob("<h", [b"Cde7"])
    with pytest.raises(data_tables.DataTableError, match="digit"):
        data_tables.build_tables(synthetic_image(), loaded)


def test_missing_resource_is_named():
    loaded = synthetic_resources()
    del loaded["SSTR"]["DANCE:212"]
    with pytest.raises(data_tables.DataTableError, match="DANCE:212"):
        data_tables.build_tables(synthetic_image(), loaded)


def test_table_address_outside_data_fails():
    with pytest.raises(data_tables.DataTableError, match="outside"):
        data_tables.read_i16_array(synthetic_image(), 0x00500000, 1)


@pytest.fixture(scope="module")
def rr2_retail():
    if not os.path.isdir(RR2_RETAIL_ROOT):
        pytest.skip("RR2 retail files not present")
    loaded = extract.load(RR2_RETAIL_ROOT)["resources"]
    return data_tables.extract(RR2_EXE, loaded), loaded


def test_retail_word_mine_structure(rr2_retail):
    tables, loaded = rr2_retail
    assert len(tables["word_mine_compound_pairs"]) == 43
    assert len(tables["word_mine_blocked_words"]) == 9
    assert [len(groups) for groups in tables["word_mine_family_words"].values()] == [16, 11]
    assert [sum(map(len, groups)) for groups in tables["word_mine_family_words"].values()] == [640, 291]
    assert [sum(map(len, groups)) for groups in tables["word_mine_family_fragments"].values()] == [302, 70]
    assert len(tables["word_mine_patterns"]) == 26
    assert sum(map(len, tables["word_mine_legal_words"])) == 1263
    data_tables.validate_against_resources(tables, set(loaded["SND"]))


def test_retail_vowel_pond_structure(rr2_retail):
    tables, _ = rr2_retail
    groups = tables["vowel_pond_word_groups"]
    assert [len(level) for level in groups.values()] == [5, 5, 10, 10]
    assert all(1 <= len(group) <= 20 for level in groups.values() for group in level)
    assert sum(len(group) for level in groups.values() for group in level) == 98 + 97 + 193 + 188
    assert len(tables["vowel_pond_demo_words"]) == 40


def test_retail_match_structure(rr2_retail):
    tables, _ = rr2_retail
    assert len(tables["match_words"]) == 366
    assert [level["stride"] for level in tables["match_levels"]] == [2, 2, 4, 3]
    spans = sorted(data_tables.match_level_span(level) for level in tables["match_levels"])
    assert spans[0][0] == 0 and spans[-1][1] == len(tables["match_words"])
    assert all(spans[index][1] == spans[index + 1][0] for index in range(len(spans) - 1))


def test_retail_dance_structure(rr2_retail):
    tables, _ = rr2_retail
    names = tables["dance_names"]
    assert {label: len(entries) for label, entries in names.items()} == {"levels_0_1": 319, "levels_2_3": 153}
    assert all(entry["name"][0].isupper() for entries in names.values() for entry in entries)
