import collections
import importlib
import os
import struct
from io import BytesIO

import pycdlib
import pytest

from pipeline.games.rrs import extract, fingerprint
from pipeline.tlc import ne_container

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RETAIL_GAMES = os.path.join(REPO_ROOT, "airef", "games")
RRS_RETAIL_ROOT = os.path.join(RETAIL_GAMES, "rrs")
EARLIER_GAMES = {"rr1": "rr1d", "rr2": "rr2d", "rr3": "rr3d", "rrk": "rrk", "rrf": "rrf"}

EXPECTED_TOTALS = {"ASEQ": 766, "COMB": 309, "LIPS": 761, "NFNT": 4, "RRGB": 287, "TEXT": 24, "WAVE": 1040}
EXPECTED_CONTAINER_TYPES = {
    "BEZEL": {"ASEQ": 86, "COMB": 3, "NFNT": 4, "RRGB": 1, "TEXT": 2, "WAVE": 19},
    "BEZSPCH": {"WAVE": 72},
    "DUNSPCH": {"LIPS": 56, "WAVE": 107},
    "EMAIL": {"ASEQ": 27, "COMB": 3, "RRGB": 1, "TEXT": 3, "WAVE": 12},
    "EMSPCH": {"LIPS": 72, "WAVE": 72},
    "JOURNAL": {"ASEQ": 17, "COMB": 3, "RRGB": 3, "TEXT": 4, "WAVE": 7},
    "JPICSPCH": {"LIPS": 61, "WAVE": 61},
    "LAANTE": {"ASEQ": 7, "COMB": 4, "RRGB": 4, "WAVE": 2},
    "LLSPCH": {"LIPS": 64, "WAVE": 64},
    "MMIRROR": {"ASEQ": 24, "COMB": 6, "RRGB": 3, "TEXT": 9, "WAVE": 8},
    "PROGRESS": {"ASEQ": 7, "COMB": 4, "RRGB": 2, "WAVE": 23},
    "RUNWAY": {"ASEQ": 47, "RRGB": 3, "WAVE": 6},
    "RUNWAYSP": {"LIPS": 102, "WAVE": 102},
    "RWANTE": {"ASEQ": 18, "COMB": 12, "RRGB": 1},
    "RWMUSIC": {"WAVE": 5},
    "SAMANIM": {"ASEQ": 67},
    "SAMSPCH": {"LIPS": 27, "WAVE": 34},
    "SAMSWSP": {"LIPS": 153, "WAVE": 152},
    "SCANTE": {"ASEQ": 4, "COMB": 2, "RRGB": 2, "WAVE": 1},
    "SCIENCE": {"ASEQ": 18, "COMB": 6, "RRGB": 1, "TEXT": 6, "WAVE": 8},
    "SCSPCH": {"LIPS": 78, "WAVE": 78},
    "SIGNIN": {"ASEQ": 7, "COMB": 1, "RRGB": 1, "WAVE": 10},
    "SKLWAYSP": {"LIPS": 148, "WAVE": 148},
    "SWANTE": {"ASEQ": 8, "COMB": 1, "RRGB": 1, "WAVE": 1},
    "SWDATA": {"ASEQ": 132, "WAVE": 36},
    "SWMUSIC": {"WAVE": 10},
    "TURRET": {"ASEQ": 9, "COMB": 3, "RRGB": 3, "WAVE": 2},
    "WORLD": {"ASEQ": 33, "COMB": 6, "RRGB": 6},
    "SW01": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW02": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW03": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW04": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW05": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW06": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW07": {"ASEQ": 7, "COMB": 7, "RRGB": 7},
    "SW08": {"ASEQ": 5, "COMB": 5, "RRGB": 5},
    "SW09": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW10": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW11": {"ASEQ": 9, "COMB": 9, "RRGB": 9},
    "SW12": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW13": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW14": {"ASEQ": 7, "COMB": 7, "RRGB": 7},
    "SW15": {"ASEQ": 9, "COMB": 9, "RRGB": 9},
    "SW16": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW17": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW18": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW19": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW20": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW21": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW22": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW23": {"ASEQ": 9, "COMB": 9, "RRGB": 9},
    "SW24": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW25": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW26": {"ASEQ": 6, "COMB": 6, "RRGB": 6},
    "SW27": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
    "SW28": {"ASEQ": 8, "COMB": 8, "RRGB": 8},
    "SW29": {"ASEQ": 5, "COMB": 5, "RRGB": 5},
    "SW30": {"ASEQ": 12, "COMB": 12, "RRGB": 12},
}
SHARED_ROOM_ART = {"SW22": "SW10", "SW23": "SW11", "SW24": "SW12"}
SYNTHETIC_TYPE_ID = 256


def ne_bytes(resource_ids, type_name=b"COMB"):
    name_records = b"".join(
        struct.pack("<HHH", 7 + len(type_name), SYNTHETIC_TYPE_ID | 0x8000, resource_id | 0x8000) + type_name + b"\0"
        for resource_id in resource_ids
    ) + struct.pack("<H", 0)
    groups = [(SYNTHETIC_TYPE_ID, [(resource_id, b"payload") for resource_id in resource_ids])]
    if type_name:
        groups.insert(0, (ne_container.NAME_TABLE_TYPE, [(1, name_records)]))
    table_size = 4 + sum(8 + 12 * len(entries) for _type_id, entries in groups)
    data_offset = 128 + table_size
    table = struct.pack("<H", 0)
    body = b""
    for type_id, entries in groups:
        table += struct.pack("<HHI", type_id | 0x8000, len(entries), 0)
        for resource_id, blob in entries:
            table += struct.pack("<HHHHI", data_offset + len(body), len(blob), 0, resource_id | 0x8000, 0)
            body += blob
    table += struct.pack("<H", 0)
    header = bytearray(128)
    header[0:2] = b"MZ"
    struct.pack_into("<I", header, 0x3C, 64)
    header[64:66] = b"NE"
    struct.pack_into("<H", header, 64 + 0x24, 64)
    return bytes(header) + table + body


@pytest.fixture(scope="module")
def rrs_loaded():
    if not os.path.isdir(RRS_RETAIL_ROOT):
        pytest.skip("RRS retail files not present")
    return extract.load(RRS_RETAIL_ROOT)


def test_retail_container_types(rrs_loaded):
    assert {name: container["types"] for name, container in rrs_loaded["containers"].items()} == EXPECTED_CONTAINER_TYPES
    assert rrs_loaded["containers"]["SW07"]["file"] == "DATA/SKILLWAY/SW07.RSC"


def test_retail_keys_are_unique_and_complete(rrs_loaded):
    assert {name: len(entries) for name, entries in rrs_loaded["resources"].items()} == EXPECTED_TOTALS
    stored = 0
    for file_name in fingerprint.CONTAINER_FILES:
        data = rrs_loaded["file_bytes"][file_name]
        table_offset = struct.unpack_from("<I", data, 0x3C)[0]
        table_offset += struct.unpack_from("<H", data, table_offset + 0x24)[0]
        raw_resources = ne_container._read_resource_table(data, table_offset, file_name)
        stored += sum(len(entries) for type_id, entries in raw_resources.items() if type_id != ne_container.NAME_TABLE_TYPE)
    assert stored == sum(EXPECTED_TOTALS.values())


def test_retail_movies(rrs_loaded):
    assert sorted(rrs_loaded["movies"]) == ["closing", "comets", "opens", "rrintr2", "song1", "song2"]
    assert all(movie[:3] == b"SMK" for movie in rrs_loaded["movies"].values())


def test_retail_rooms_share_art(rrs_loaded):
    for room, original in SHARED_ROOM_ART.items():
        for type_name in ("ASEQ", "RRGB"):
            entries = rrs_loaded["resources"][type_name]
            copied = {key.split(":")[1]: blob for key, blob in entries.items() if key.startswith(f"{room}:")}
            assert copied == {key.split(":")[1]: blob for key, blob in entries.items() if key.startswith(f"{original}:")}


def test_no_file_matches_an_earlier_game(rrs_loaded):
    earlier_paths = collections.defaultdict(list)
    for game_id, directory in EARLIER_GAMES.items():
        earlier = importlib.import_module(f"pipeline.games.{game_id}.fingerprint")
        retail_path = os.path.join(RETAIL_GAMES, directory)
        source = earlier.locate(retail_path) if os.path.isdir(retail_path) else None
        if source is None:
            continue
        for file_name in earlier.REQUIRED_FILES:
            path = source.names[file_name.upper()]
            earlier_paths[os.path.getsize(path)].append(path)
    if not earlier_paths:
        pytest.skip("no earlier game retail files present")
    for file_name, data in rrs_loaded["file_bytes"].items():
        for path in earlier_paths[len(data)]:
            with open(path, "rb") as file_handle:
                other = {file_name: file_handle.read()}
            assert fingerprint.hash_files(other) != fingerprint.hash_files({file_name: data}), path


def test_required_file_counts():
    assert len(fingerprint.CONTAINER_FILES) == 58
    assert len(set(fingerprint.REQUIRED_FILES)) == len(fingerprint.REQUIRED_FILES) == 66


def test_collect_resources_keys():
    containers, resources = extract.collect_resources({"DATA/A.RSC": ne_bytes([5, 6]), "DATA/B.RSC": ne_bytes([5])})
    assert containers["A"] == {"file": "DATA/A.RSC", "types": {"COMB": 2}}
    assert resources == {"COMB": {"A:5": b"payload", "A:6": b"payload", "B:5": b"payload"}}


def test_unnamed_type_fails():
    with pytest.raises(extract.UnknownResourceTypeError, match="DATA/A.RSC: unnamed resource type 256"):
        extract.collect_resources({"DATA/A.RSC": ne_bytes([5], type_name=b"")})


def test_duplicate_resources_fail():
    with pytest.raises(ne_container.NeFormatError, match="duplicate resource"):
        extract.collect_resources({"DATA/A.RSC": ne_bytes([5, 5])})
    with pytest.raises(extract.DuplicateResourceError, match="container A already loaded"):
        extract.collect_resources({"DATA/A.RSC": ne_bytes([5]), "DATA/SKILLWAY/a.rsc": ne_bytes([5])})


def write_tree(root, skipped=""):
    for path in fingerprint.REQUIRED_FILES:
        if path == skipped:
            continue
        target = os.path.join(root, *path.lower().split("/"))
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as file_handle:
            file_handle.write(path.encode("ascii"))


def test_missing_room_is_named(tmp_path):
    write_tree(str(tmp_path), skipped="DATA/SKILLWAY/SW30.RSC")
    with pytest.raises(fingerprint.RetailNotFoundError, match="missing DATA/SKILLWAY/SW30.RSC$"):
        fingerprint.open_source(str(tmp_path))
    assert fingerprint.locate(str(tmp_path)) is None


def test_tree_reads_in_any_case(tmp_path):
    write_tree(str(tmp_path))
    source = fingerprint.open_source(str(tmp_path))
    assert source.read("DATA/SKILLWAY/SW07.RSC") == b"DATA/SKILLWAY/SW07.RSC"


def test_iso_root(tmp_path):
    iso_path = os.path.join(str(tmp_path), "disc.iso")
    iso = pycdlib.PyCdlib()
    iso.new()
    for folder in ("RR2G", "DATA", "DATA/SKILLWAY"):
        iso.add_directory(f"/{folder}")
    for path in fingerprint.REQUIRED_FILES:
        data = path.encode("ascii")
        iso.add_fp(BytesIO(data), len(data), f"/{path};1")
    iso.write(iso_path)
    iso.close()
    source = fingerprint.open_source(iso_path)
    assert source.read("RR2G/RR2GW32.EXE") == b"RR2G/RR2GW32.EXE"
