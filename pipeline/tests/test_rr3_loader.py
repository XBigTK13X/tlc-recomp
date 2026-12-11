import os
import struct

import pytest

from pipeline.games.rr3 import extract, fingerprint, resource_directory

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d")

EXPECTED_CONTAINER_TYPES = {
    "RR300": {"FFFF": 24, "FNT_": 2, "GGGG": 70, "RRGB": 13, "TTTT": 109},
    "RR301": {"GGGG": 73, "RRGB": 11, "TTTT": 110},
    "RR302": {"GGGG": 57, "RRGB": 6, "TTTT": 64},
    "RR303": {"GGGG": 6, "RRGB": 3},
    "RR304": {"GGGG": 4, "RRGB": 2},
    "RR305": {"GGGG": 4, "RRGB": 2},
    "RR306": {"GGGG": 17, "RRGB": 4},
    "RR307": {"GGGG": 21, "RRGB": 2},
    "OPENING": {"WAVX": 65},
    "SCOOPWHO": {"WAVX": 48},
    "LEVEL1": {"SNDB": 6, "WAVX": 180},
    "LEVEL2": {"SNDB": 6, "WAVX": 278},
    "LEVEL3": {"SNDB": 6, "WAVX": 324},
    "LEVEL4": {"SNDB": 6, "WAVX": 455},
    "HNDSPK1": {"WAVX": 106},
    "HNDSPK2": {"WAVX": 129},
    "HNDSPK3": {"WAVX": 240},
    "HNDSPK4": {"WAVX": 210},
    "SNEAK1": {"WAVX": 122},
    "SNEAK2": {"WAVX": 155},
    "SNEAK3": {"WAVX": 116},
    "SOUNDFX": {"SNDB": 14, "WAVX": 201},
}
EXPECTED_DIRECTORY_TYPES = {"FFFF": 24, "FNT_": 2, "GGGG": 252, "RRGB": 43, "SNDB": 38, "TTTT": 283, "WAVX": 2628}


@pytest.fixture(scope="module")
def rr3_loaded():
    if not os.path.isdir(RR3_RETAIL_ROOT):
        pytest.skip("RR3 retail files not present")
    return extract.load(RR3_RETAIL_ROOT)


def test_container_files_match_inventory():
    names = [extract.container_name(file_name) for file_name in fingerprint.CONTAINER_FILES]
    assert sorted(names) == sorted(EXPECTED_CONTAINER_TYPES)
    assert len(fingerprint.MUSIC_FILES) == 8


def test_per_container_type_counts(rr3_loaded):
    actual = {name: info["types"] for name, info in rr3_loaded["containers"].items()}
    assert actual == EXPECTED_CONTAINER_TYPES


def test_resource_keys_cover_container_counts(rr3_loaded):
    expected_total = sum(sum(types.values()) for types in EXPECTED_CONTAINER_TYPES.values())
    actual_total = sum(len(entries) for entries in rr3_loaded["resources"].values())
    assert actual_total == expected_total


def test_music_files_load(rr3_loaded):
    assert sorted(rr3_loaded["music"]) == sorted(fingerprint.MUSIC_FILES)
    for blob in rr3_loaded["music"].values():
        assert blob[:4] == b"MThd"


def test_sixteen_bit_build_is_not_loaded(rr3_loaded):
    assert not any(name.startswith("RR3WIN16") for name in rr3_loaded["file_bytes"])
    assert "RR3WINCD.EXE" not in rr3_loaded["file_bytes"]


def test_missing_required_file_is_named(tmp_path):
    game_directory = os.path.join(str(tmp_path), "rr3win32")
    os.makedirs(game_directory)
    missing_name = "LEVEL3.DLL"
    for file_name in fingerprint.REQUIRED_FILES:
        if file_name == missing_name:
            continue
        with open(os.path.join(game_directory, file_name.lower()), "wb") as file_handle:
            file_handle.write(b"")
    with pytest.raises(fingerprint.RetailNotFoundError, match=missing_name):
        fingerprint.open_source(str(tmp_path))
    assert fingerprint.locate(str(tmp_path)) is None


def test_unnamed_types_fail():
    parsed = {"types": {}, "unnamed": {200: {1: b"RIFF\x00\x00\x00\x00WAVE"}}}
    with pytest.raises(extract.UnknownResourceTypeError, match="200"):
        extract.named_types(parsed, "SYNTHETIC.DLL")


def test_directory_parser_synthetic():
    text = b"1 FNT_ rr300.DLL\r\n2 GGGG Level1.DLL\r\n \r\n\x1a"
    assert resource_directory.parse(text) == [("FNT_", 1, "RR300.DLL"), ("GGGG", 2, "LEVEL1.DLL")]
    with pytest.raises(resource_directory.ResourceDirectoryError):
        resource_directory.parse(b"1 FNT_\r\n")


def test_directory_compare_synthetic():
    entries = [("GGGG", 1, "A.DLL"), ("GGGG", 1, "B.DLL"), ("TTTT", 2, "A.DLL")]
    containers = {"A": {("GGGG", 1), ("WAVX", 9)}, "B": {("GGGG", 1)}}
    result = resource_directory.compare(entries, containers)
    assert result["duplicates"] == [("GGGG", 1)]
    assert result["missing_from_container"] == [("TTTT", 2, "A.DLL")]
    assert result["unlisted"] == [("A", "WAVX", 9)]


def test_directory_resource_is_found_by_name():
    data = _synthetic_executable(b"7 TTTT x.DLL\r\n")
    assert resource_directory.read(data) == [("TTTT", 7, "X.DLL")]


def test_directory_retail_counts(rr3_loaded):
    entries = resource_directory.read(rr3_loaded["file_bytes"]["RR3WIN.EXE"])
    counts = {}
    for type_name, _resource_id, _container in entries:
        counts[type_name] = counts.get(type_name, 0) + 1
    assert counts == EXPECTED_DIRECTORY_TYPES
    assert len(entries) == 3270


def test_directory_matches_containers(rr3_loaded):
    entries = resource_directory.read(rr3_loaded["file_bytes"]["RR3WIN.EXE"])
    held = {}
    for type_name, resources in rr3_loaded["resources"].items():
        for key in resources:
            name, resource_id = key.split(":")
            held.setdefault(name, set()).add((type_name, int(resource_id)))
    result = resource_directory.compare(entries, held)
    assert result["duplicates"] == []
    assert result["missing_from_container"] == []
    assert len(result["unlisted"]) == 1
    assert result["unlisted"][0][:2] == ("HNDSPK2", "WAVX")


def _synthetic_executable(payload):
    section_rva = 0x1000
    raw_pointer = 0x200
    name = "Resource_Directory".upper().encode("utf-16le")
    name_record = struct.pack("<H", len("Resource_Directory")) + name
    root = struct.pack("<IIHHHH", 0, 0, 0, 0, 1, 0) + struct.pack("<II", 0x80000000 | 0x100, 0x80000000 | 0x20)
    type_level = struct.pack("<IIHHHH", 0, 0, 0, 0, 0, 1) + struct.pack("<II", 1, 0x80000000 | 0x40)
    language_level = struct.pack("<IIHHHH", 0, 0, 0, 0, 0, 1) + struct.pack("<II", 0, 0x60)
    data_entry = struct.pack("<IIII", section_rva + 0x200, len(payload), 0, 0)
    section = bytearray(0x200 + len(payload))
    section[0 : len(root)] = root
    section[0x20 : 0x20 + len(type_level)] = type_level
    section[0x40 : 0x40 + len(language_level)] = language_level
    section[0x60 : 0x60 + len(data_entry)] = data_entry
    section[0x100 : 0x100 + len(name_record)] = name_record
    section[0x200:] = payload
    header = bytearray(raw_pointer)
    header[0:2] = b"MZ"
    struct.pack_into("<I", header, 0x3C, 0x40)
    header[0x40:0x44] = b"PE\x00\x00"
    struct.pack_into("<H", header, 0x40 + 6, 1)
    struct.pack_into("<H", header, 0x40 + 20, 224)
    struct.pack_into("<I", header, 0x40 + 24 + 96 + 16, section_rva)
    entry = 0x40 + 24 + 224
    header[entry : entry + 8] = b".rsrc\x00\x00\x00"
    struct.pack_into("<IIII", header, entry + 8, len(section), section_rva, len(section), raw_pointer)
    return bytes(header) + bytes(section)
