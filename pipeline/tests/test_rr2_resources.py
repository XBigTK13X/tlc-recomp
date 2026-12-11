import os
import struct

import pytest

from pipeline.games.rr2 import extract
from pipeline.games.rr2 import resources as rr2_resources

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR2_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr2d")

EXPECTED_COUNTS = {
    "WMGW": {
        "VP:9000": 103,
        "VP:9001": 102,
        "VP:9002": 203,
        "VP:9003": 198,
        "VP:9100": 40,
        "WM:11002": 640,
        "WM:11003": 291,
        "WM:11004": 26,
    },
    "WMBW": {"WM:11002": 302, "WM:11003": 70},
    "WMLF": {"WM:11004": 26},
    "STRN": {"WM:11000": 86},
    "SSTR": {"DANCE:212": 319, "DANCE:213": 153, "MATCH:6128": 366},
    "LIPS": {"WM:11000": 11, "WM:11001": 2},
}

EXPECTED_GROUP_SIZES = {
    "VP:9000": 5,
    "VP:9001": 5,
    "VP:9002": 10,
    "VP:9003": 10,
    "VP:9100": 1,
    "WM:11002": 1,
    "WM:11003": 1,
    "WM:11004": 1,
}

EXPECTED_SOUND_CONTAINERS = {
    "VP": {"VPSOUND"},
    "WM:11002": {"WMSOUND1"},
    "WM:11003": {"WMSOUND2"},
    "WM:11004": {"WMSOUND2"},
}


def word_record(sound_id, word):
    return struct.pack("<h", sound_id) + word.ljust(rr2_resources.WORD_FIELD_SIZE, b"\x00")


def fixed(word, size):
    return word.ljust(size, b"\x00")


def pascal(*strings):
    return b"".join(bytes([len(text)]) + text for text in strings)


def lips_record(values, byte_order):
    prefix = "<" if byte_order == "little" else ">"
    padded = list(values) + [-1] + [0] * (rr2_resources.LIPS_RECORD_VALUES - len(values) - 1)
    return struct.pack(prefix + "%dh" % rr2_resources.LIPS_RECORD_VALUES, *padded)


def test_wmgw_good_with_padding_and_groups():
    blob = word_record(7, b"abc") + word_record(8, b"xyz") + word_record(-1, b"XXX") + word_record(9, b"q")
    records = rr2_resources.parse_wmgw(blob + b"\x00" * 20)
    assert records == [(7, "abc"), (8, "xyz"), (-1, "XXX"), (9, "q")]
    assert rr2_resources.split_groups(records) == [[(7, "abc"), (8, "xyz")], [(9, "q")]]


def test_wmgw_rejects_bad_input():
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(word_record(7, b"abc")[:9])
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(word_record(7, b"Abc"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(word_record(0, b"abc"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(struct.pack("<h", 7) + b"abcdefghij")
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(word_record(7, b"abc") + b"\x00" + word_record(8, b"xyz"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(word_record(7, b"abc") + b"\x00" * 12 + word_record(8, b"xyz"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmgw(b"\x00" * 24)


def test_wmbw_good_and_bad():
    assert rr2_resources.parse_wmbw(fixed(b"ab", 6) + fixed(b"xyz", 6) + b"\x00" * 6) == ["ab", "xyz"]
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmbw(fixed(b"ab", 6) + b"abc")
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmbw(b"abcdef")
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmbw(fixed(b"a1", 6))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmbw(fixed(b"ab", 5) + fixed(b"xyz", 6))


def wmlf_blob(group_count):
    blob = b""
    for index in range(group_count):
        blob += fixed(b"ab", 8) * (index % 3) + fixed(b"XXX", 8)
    return blob


def test_wmlf_good_with_padding():
    groups = rr2_resources.parse_wmlf(wmlf_blob(rr2_resources.LETTER_GROUP_COUNT) + b"\x00" * 30)
    assert len(groups) == rr2_resources.LETTER_GROUP_COUNT
    assert [len(group) for group in groups[:4]] == [0, 1, 2, 0]


def test_wmlf_rejects_bad_input():
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmlf(wmlf_blob(rr2_resources.LETTER_GROUP_COUNT - 1))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmlf(wmlf_blob(rr2_resources.LETTER_GROUP_COUNT)[:-4])
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmlf(wmlf_blob(rr2_resources.LETTER_GROUP_COUNT) + fixed(b"ab", 8))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmlf(fixed(b"aB", 8) + wmlf_blob(rr2_resources.LETTER_GROUP_COUNT))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_wmlf(fixed(b"ab", 7) + wmlf_blob(rr2_resources.LETTER_GROUP_COUNT))


def test_strn_good_and_bad():
    assert rr2_resources.parse_strn(bytes([2]) + pascal(b"ab", b"xyz") + b"\x00" * 9) == ["ab", "xyz"]
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_strn(bytes([3]) + pascal(b"ab", b"xyz"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_strn(bytes([2]) + pascal(b"ab", b"xyz")[:-1])
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_strn(bytes([1]) + pascal(b"ab", b"xyz"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_strn(bytes([1]) + pascal(b"Ab"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_strn(bytes([0]))


def test_sstr_good_and_bad():
    blob = struct.pack("<h", 3) + pascal(b"Ab1", b"", b"xy") + b"\x00" * 5
    assert rr2_resources.parse_sstr(blob) == ["Ab1", "", "xy"]
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_sstr(struct.pack("<h", 4) + pascal(b"Ab1", b"", b"xy"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_sstr(struct.pack("<h", 1) + pascal(b"Ab1", b"xy"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_sstr(struct.pack("<h", 1) + pascal(b"a b"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_sstr(b"\x01")
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_sstr(struct.pack("<h", -1) + pascal(b"ab"))


def test_lips_good_mixed_byte_order_and_padding():
    blob = lips_record([6, 2, 0], "little") + lips_record([5, 1, 100], "big") + b"\x00" * 16
    assert rr2_resources.parse_lips(blob) == [
        {"byte_order": "little", "values": [6, 2, 0]},
        {"byte_order": "big", "values": [5, 1, 100]},
    ]


def test_lips_rejects_bad_input():
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_lips(lips_record([1, 2], "little")[:40])
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_lips(struct.pack("<24h", *([1] * 24)))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_lips(lips_record([101], "little"))
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_lips(lips_record([1], "little")[:-2] + b"\x01\x00")
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse_lips(lips_record([1], "little") + b"\x00" * 48 + lips_record([1], "little"))


def test_unknown_type_fails():
    with pytest.raises(rr2_resources.ResourceFormatError):
        rr2_resources.parse("ASEQ", b"")


@pytest.fixture(scope="module")
def rr2_loaded_resources():
    if not os.path.isdir(RR2_RETAIL_ROOT):
        pytest.skip("RR2 retail files not present")
    return extract.load(RR2_RETAIL_ROOT)["resources"]


def test_retail_record_counts(rr2_loaded_resources):
    for type_name, expected in EXPECTED_COUNTS.items():
        blobs = rr2_loaded_resources[type_name]
        assert set(blobs) == set(expected)
        for key, blob in blobs.items():
            assert len(rr2_resources.parse(type_name, blob)) == expected[key], key


def test_retail_wmgw_groups_and_sound_ids(rr2_loaded_resources):
    sound_containers = {}
    for key in rr2_loaded_resources["SND"]:
        container, resource_id = key.split(":")
        sound_containers.setdefault(int(resource_id), set()).add(container)
    for key, blob in rr2_loaded_resources["WMGW"].items():
        records = rr2_resources.parse_wmgw(blob)
        groups = rr2_resources.split_groups(records)
        assert len(groups) == EXPECTED_GROUP_SIZES[key], key
        assert all(group for group in groups)
        expected_containers = EXPECTED_SOUND_CONTAINERS.get(key, EXPECTED_SOUND_CONTAINERS.get(key.split(":")[0]))
        for group in groups:
            for sound_id, word in group:
                assert sound_containers.get(sound_id, set()) & expected_containers, (key, sound_id)
                assert 1 <= len(word) < rr2_resources.WORD_FIELD_SIZE


def test_retail_word_lists_structure(rr2_loaded_resources):
    letter_groups = rr2_resources.parse_wmlf(rr2_loaded_resources["WMLF"]["WM:11004"])
    level_words = rr2_resources.parse_wmgw(rr2_loaded_resources["WMGW"]["WM:11004"])
    assert len(letter_groups) == len(level_words)
    assert all(group for group in letter_groups)
    assert all(len(word) < rr2_resources.LETTER_WORD_RECORD_SIZE for group in letter_groups for word in group)
    for blob in rr2_loaded_resources["WMBW"].values():
        assert all(len(fragment) < rr2_resources.FRAGMENT_RECORD_SIZE for fragment in rr2_resources.parse_wmbw(blob))
    assert all(text for text in rr2_resources.parse_strn(rr2_loaded_resources["STRN"]["WM:11000"]))


def test_retail_sstr_character_classes(rr2_loaded_resources):
    for key in ("DANCE:212", "DANCE:213"):
        names = rr2_resources.parse_sstr(rr2_loaded_resources["SSTR"][key])
        assert all(name[0].isupper() and name[1:-1].islower() and name[-1] in "012" for name in names), key
    match_words = rr2_resources.parse_sstr(rr2_loaded_resources["SSTR"]["MATCH:6128"])
    assert sum(1 for word in match_words if not word) == 23
    assert all(len(word) <= 5 for word in match_words)


def test_retail_lips_byte_orders(rr2_loaded_resources):
    first = rr2_resources.parse_lips(rr2_loaded_resources["LIPS"]["WM:11000"])
    second = rr2_resources.parse_lips(rr2_loaded_resources["LIPS"]["WM:11001"])
    assert [record["byte_order"] for record in first].count("big") == 1
    assert {record["byte_order"] for record in second} == {"big"}
    assert all(record["values"] for record in first + second)
