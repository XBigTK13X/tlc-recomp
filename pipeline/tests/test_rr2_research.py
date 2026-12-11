import os
import struct

import pytest

from pipeline.tlc.research import cutscene_scripts, resource_index
from pipeline.games.rr1.research import retail_layout as rr1_layout
from pipeline.games.rr2.research import retail_layout as rr2_layout

from .conftest import REPO_ROOT

RR2_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr2d")
RR2_DECOMP_DIR = os.path.join(REPO_ROOT, "work", "decomp", "rr2")


class FakeIndex:
    def describe(self, type_name, number):
        return f"{type_name}:{number}"


def test_search_order_names_the_resolving_container():
    resources = {"SND": {"LATE:7": b"", "EARLY:7": b"", "LATE:8": b""}, "ASEQ": {"LATE:7": b""}}
    index = resource_index.ResourceIndex(resources, ("EARLY", "LATE"))
    assert index.describe("SND", 7) == "EARLY:7 (resolves here; shadows LATE:7)"
    assert index.describe("SND", 8) == "LATE:8"
    assert index.resolve("SND", 7) == "EARLY"
    assert index.describe_any(7) == "ASEQ LATE:7, SND EARLY:7 (resolves here; shadows LATE:7)"


def test_without_search_order_output_is_unchanged():
    resources = {"SND": {"LATE:7": b"", "EARLY:7": b""}}
    index = resource_index.ResourceIndex(resources)
    assert index.describe("SND", 7) == "EARLY:7 / LATE:7"
    assert index.describe_any(7) == "SND EARLY:7, SND LATE:7"


def test_timed_wait_dialect_operations():
    index = FakeIndex()
    operations = cutscene_scripts.operations_for(rr2_layout)
    assert cutscene_scripts.describe(index, (27, 3, 0, 0), operations) == "block for 1500 ms (3 x 500 ms)"
    assert cutscene_scripts.describe(index, (28, 0, 0, 0), operations) == "stop sound"
    assert cutscene_scripts.describe(index, (2, 0, 0, 0), operations) == "unknown operation 2"
    assert cutscene_scripts.describe(index, (1, 607, 5, 0), operations) == "play sound SND:607"
    assert cutscene_scripts.operations_for(rr1_layout) is cutscene_scripts.OPERATIONS


def test_container_search_order_matches_executable_table():
    if not os.path.isdir(os.path.join(RR2_RETAIL_ROOT, "RR2CDWIN")):
        pytest.skip("RR2 retail files not present")
    from pipeline.games.rr2 import extract, fingerprint
    from pipeline.tlc.pe_image import PeImage

    loaded = extract.load(RR2_RETAIL_ROOT)
    image = PeImage(loaded["file_bytes"][fingerprint.EXECUTABLE])
    names = []
    for position in range(len(rr2_layout.CONTAINER_SEARCH_ORDER)):
        pointer = struct.unpack("<I", image.read_bytes(rr2_layout.CONTAINER_OPEN_TABLE_VA + position * 4, 4))[0]
        names.append(os.path.splitext(image.read_c_string(pointer, 32).decode("ascii"))[0].upper())
    assert tuple(names) == rr2_layout.CONTAINER_SEARCH_ORDER
    assert set(names) == set(loaded["containers"])


def test_research_outputs_from_retail(tmp_path):
    if not os.path.isdir(os.path.join(RR2_RETAIL_ROOT, "RR2CDWIN")) or not os.path.isdir(RR2_DECOMP_DIR):
        pytest.skip("RR2 retail files or work/decomp/rr2 not present")
    from pipeline.games.rr2.research.__main__ import OUTPUT_FILES, run

    output_dir = os.path.join(str(tmp_path), "research")
    result = run(RR2_RETAIL_ROOT, RR2_DECOMP_DIR, output_dir)
    for name in OUTPUT_FILES:
        assert os.path.getsize(os.path.join(output_dir, name)) > 0
    confirmed = [table for table in result["tables"].values() if table.confirmed]
    assert len(confirmed) == 13
    assert len(result["tables"]) == 15
    assert len(result["cutscenes"]) == 3
    assert {"SND", "ASEQ", "PMAP", "RRGB", "NFNT"} <= {type_name for type_name, _index in result["loaders"].values()}
    with open(os.path.join(output_dir, "cutscene_scripts.md"), encoding="utf-8") as file_handle:
        assert "unknown operation" not in file_handle.read()
    with open(os.path.join(output_dir, "hotspot_tables.md"), encoding="utf-8") as file_handle:
        assert sum(1 for line in file_handle if line.startswith("| `")) == 91
    with open(os.path.join(output_dir, "resource_references.md"), encoding="utf-8") as file_handle:
        references = file_handle.read()
    for resolved in ("SIGNIN:801", "MATCHSND:7000", "RR2SOUND:600", "POPRR2:22001", "TITLESND:1000"):
        assert f"{resolved} (resolves here; shadows" in references
