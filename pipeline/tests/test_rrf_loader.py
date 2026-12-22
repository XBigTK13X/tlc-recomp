import collections
import os
import struct
from io import BytesIO

import pycdlib
import pytest

from pipeline.games.rrf import df_container, extract, fingerprint
from pipeline.games.rrf.df_container import ContainerError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")

STORED_KINDS_CD = {"XXXX": 1602, "KWAV": 1165, "ANG": 139, "CHR": 13, "SNCM": 3, "FNT0": 2, "P800": 2}
COMPRESSED_KINDS_HD = {"ANG": 229, "CHR": 43, "XXXX": 34, "FNT0": 6, "SNCM": 3, "KWAV": 1}
STORED_KINDS_HD = {"SNCM": 177, "SNC": 1, "XXXX": 1}
UNTAGGED_TEXT_HD = 5
SHARED_IDS = list(range(3108, 3120))


def entry_bytes(tag, payload, flag=0, header_size=16, declared_size=None):
    size = len(payload) if declared_size is None else declared_size
    return struct.pack("<4sIII", tag, flag, header_size, size) + payload


def container_bytes(slots, first_id=0, magic=b"DF\0\0"):
    offsets = []
    body = b""
    for slot in slots:
        offsets.append(len(body))
        body += slot
    return struct.pack(f"<4sII{len(slots)}I", magic, first_id, len(slots), *offsets) + body


SLOTS = [b"", entry_bytes(b"ANG\0", b"picture"), b"", b"", entry_bytes(b"KWAV", b"COMPxy", 1, 16, 900), b""]


@pytest.fixture(scope="module")
def rrf_loaded():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    return extract.load(RRF_RETAIL_ROOT)


def kind_counts(entries, flag):
    return collections.Counter(entry["kind"] for entry in entries.values() if entry["flag"] == flag)


def test_retail_counts(rrf_loaded):
    hard_disk, disc = rrf_loaded["entries"]["HD"], rrf_loaded["entries"]["CD"]
    assert (len(hard_disk), len(disc)) == (500, 2926)
    assert kind_counts(disc, df_container.STORED) == STORED_KINDS_CD
    assert kind_counts(disc, df_container.COMPRESSED) == {}
    assert kind_counts(hard_disk, df_container.STORED) == STORED_KINDS_HD
    compressed = kind_counts(hard_disk, df_container.COMPRESSED)
    assert {kind: compressed[kind] for kind in COMPRESSED_KINDS_HD} == COMPRESSED_KINDS_HD
    assert sum(compressed.values()) - sum(COMPRESSED_KINDS_HD.values()) == UNTAGGED_TEXT_HD
    assert rrf_loaded["containers"]["CD"][1] == disc[1]["payload"]


def test_retail_shared_ids(rrf_loaded):
    hard_disk, disc = rrf_loaded["entries"]["HD"], rrf_loaded["entries"]["CD"]
    assert sorted(set(hard_disk) & set(disc)) == SHARED_IDS
    for resource_id in SHARED_IDS:
        assert hard_disk[resource_id]["flag"] == df_container.COMPRESSED
        assert hard_disk[resource_id]["kind"] == disc[resource_id]["kind"] == "ANG"
        assert hard_disk[resource_id]["declared_size"] == disc[resource_id]["declared_size"]


def test_retail_files(rrf_loaded):
    assert sorted(rrf_loaded["file_bytes"]) == ["RRF.EXE", "RRF.INI"]
    assert len(rrf_loaded["movies"]) == 35
    assert all(movie[:3] == b"SMK" for movie in rrf_loaded["movies"].values())
    movie_root = os.path.join(RRF_RETAIL_ROOT, "DATA", "MOVIES")
    assert sum(len(files) for _directory, _folders, files in os.walk(movie_root)) == 35


def test_container_round_trip():
    entries = df_container.parse(container_bytes(SLOTS), "synthetic")
    assert entries == {
        1: {"flag": 0, "kind": "ANG", "declared_size": 7, "payload": b"picture"},
        4: {"flag": 1, "kind": "KWAV", "declared_size": 900, "payload": b"COMPxy"},
    }
    assert sorted(df_container.parse(container_bytes(SLOTS, first_id=700), "synthetic")) == [701, 704]


def test_truncated_container_fails():
    data = container_bytes(SLOTS)
    for length in (0, 11, 20, len(data) - 1):
        with pytest.raises(ContainerError):
            df_container.parse(data[:length], "synthetic")


@pytest.mark.parametrize(
    "data, message",
    [
        (container_bytes(SLOTS, magic=b"FD\0\0"), "bad magic"),
        (struct.pack("<4sII", b"DF\0\0", 0, 5000), "5000 slots do not fit"),
        (container_bytes([entry_bytes(b"ANG\0", b"data", header_size=20), b""]), "header size 20"),
        (container_bytes([entry_bytes(b"ANG\0", b"data", declared_size=9), b""]), "declares 9 bytes but stores 4"),
        (container_bytes([entry_bytes(b"ANG\0", b"data", flag=2), b""]), "unknown flag 2"),
        (container_bytes([b"short", b""]), "cannot hold an entry header"),
        (struct.pack("<4sII2I", b"DF\0\0", 0, 2, 0, 99) + b"x" * 40, "synthetic:0: ends at 119, past the end"),
        (struct.pack("<4sII2I", b"DF\0\0", 0, 2, 8, 0) + b"x" * 40, "before its start"),
        (container_bytes(SLOTS) + b"extra", "last slot points to"),
    ],
)
def test_bad_containers_fail(data, message):
    with pytest.raises(ContainerError, match=message):
        df_container.parse(data, "synthetic")


def write_tree(root, skipped=""):
    for path in fingerprint.REQUIRED_FILES:
        if path == skipped:
            continue
        target = os.path.join(root, *path.lower().split("/"))
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as file_handle:
            file_handle.write(path.encode("ascii"))


def test_missing_file_is_named(tmp_path):
    write_tree(str(tmp_path), skipped="DATA/EDATA_CD.DF")
    with pytest.raises(fingerprint.RetailNotFoundError, match="missing DATA/EDATA_CD.DF$"):
        fingerprint.open_source(str(tmp_path))
    assert fingerprint.locate(str(tmp_path)) is None


def test_tree_reads_in_any_case(tmp_path):
    write_tree(str(tmp_path))
    source = fingerprint.open_source(str(tmp_path))
    assert source.read("DATA/MOVIES/CLOCKHRS/CHSP07.SMK") == b"DATA/MOVIES/CLOCKHRS/CHSP07.SMK"


def test_iso_root(tmp_path):
    iso_path = os.path.join(str(tmp_path), "disc.iso")
    iso = pycdlib.PyCdlib()
    iso.new()
    folders = {os.path.dirname(path) for path in fingerprint.REQUIRED_FILES} | {"DATA/MOVIES"}
    for folder in sorted(folders - {""}):
        iso.add_directory(f"/{folder}")
    for path in fingerprint.REQUIRED_FILES:
        data = path.encode("ascii")
        iso.add_fp(BytesIO(data), len(data), f"/{path};1")
    iso.write(iso_path)
    iso.close()
    source = fingerprint.open_source(iso_path)
    assert source.read("DATA/EDATA_CD.DF") == b"DATA/EDATA_CD.DF"
