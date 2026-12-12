import os
import re

import pytest

from pipeline.games.rr3.research import __main__ as research_main
from pipeline.games.rr3.research import retail_layout

from .conftest import REPO_ROOT

RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d")
DECOMP_DIR = os.path.join(REPO_ROOT, "work", "decomp", "rr3")

pytestmark = pytest.mark.skipif(
    not (os.path.isdir(RETAIL_ROOT) and os.path.isfile(os.path.join(DECOMP_DIR, "rr3win_decompiled.c"))),
    reason="RR3 retail files or decomp not present",
)

EXPECTED_LOADER_COUNT = 16
EXPECTED_HOTSPOT_COUNT = 62
EXPECTED_RESOURCE_ID_COUNT = 2874
EXPECTED_LOAD_LINE_COUNT = 249


@pytest.fixture(scope="module")
def outputs(tmp_path_factory):
    output_dir = str(tmp_path_factory.mktemp("rr3_research"))
    result = research_main.run(RETAIL_ROOT, DECOMP_DIR, output_dir)
    texts = {}
    for name in research_main.OUTPUT_FILES:
        with open(os.path.join(output_dir, name), "r", encoding="utf-8") as handle:
            texts[name] = handle.read()
    return result, texts


def test_every_typed_wrapper_is_a_loader(outputs):
    result, _texts = outputs
    loaders = result["loaders"]
    assert len(loaders) == EXPECTED_LOADER_COUNT
    for address, type_name in retail_layout.RESOURCE_TYPED_WRAPPERS.items():
        assert loaders[f"FUN_{address:08x}"][0] == type_name


def test_sound_start_loader_takes_the_id_second(outputs):
    result, _texts = outputs
    assert result["loaders"][f"FUN_{0x0041475C:08x}"] == ("WAVX", 1)


def test_scene_map_names_the_hub_and_its_destinations(outputs):
    _result, texts = outputs
    scene_text = texts["scene_map.md"]
    assert f"## Hub `FUN_{retail_layout.HUB_VA:08x}`" in scene_text
    for name, address in zip(retail_layout.HUB_ACTIVITY_NAMES, retail_layout.HUB_ACTIVITY_VAS):
        assert f"## Scene {name} `FUN_{address:08x}`" in scene_text
        assert re.search(rf"\| {name} \| `FUN_{address:08x}` @ {address:08x} \| yes \|", scene_text)


def test_every_hotspot_has_an_owner_unit_except_none(outputs):
    result, _texts = outputs
    hotspots = result["hotspots"]
    assert sum(len(entries) for entries in hotspots.values()) == EXPECTED_HOTSPOT_COUNT
    assert not any(key.startswith("no screen") for key in hotspots)


def test_hotspot_rows_decode_with_id_first_order(outputs):
    _result, texts = outputs
    hotspot_text = texts["hotspot_tables.md"]
    assert "(0,0) size 512x384 -> (512,384), id 13" in hotspot_text
    assert "(434,300) size 66x81 -> (500,381), id 27" in hotspot_text
    assert "Data rows for" in hotspot_text
    assert "- row 3:" in hotspot_text


def test_resource_references_cover_the_directory(outputs):
    _result, texts = outputs
    reference_text = texts["resource_references.md"]
    assert len(re.findall(r"^## \d+ \(0x", reference_text, re.MULTILINE)) == EXPECTED_RESOURCE_ID_COUNT
    assert len(re.findall(r"^- loads ", reference_text, re.MULTILINE)) == EXPECTED_LOAD_LINE_COUNT


def test_resource_references_name_the_container_through_the_directory(outputs):
    _result, texts = outputs
    assert re.search(r"^- loads \w+ RR3\d\d:\d+ in ", texts["resource_references.md"], re.MULTILINE)
