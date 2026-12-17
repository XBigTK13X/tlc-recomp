import os

import pytest

from pipeline.games.rrk.research import __main__ as research, retail_layout
from pipeline.games.rrk.research.name_references import template_pattern
from pipeline.tlc.research import decomp_source

REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RETAIL_ROOT = os.path.join(REPOSITORY_ROOT, "airef", "games", "rrk")
DECOMP_DIRECTORY = os.path.join(REPOSITORY_ROOT, "work", "decomp", "rrk")


def test_template_pattern():
    assert template_pattern("ANI_SET%d%d").fullmatch("ANI_SET12")
    assert template_pattern("SND_SET%02d").fullmatch("snd_set07")
    assert not template_pattern("SND_SET%02d").fullmatch("SND_SET7")
    assert template_pattern("SND_SET%3.3d").fullmatch("SND_SET007")
    assert template_pattern("STR_%s_0%c").fullmatch("STR_ONE_TWO_0A")
    assert not template_pattern("ANI_SET").fullmatch("ANI_SET1")


@pytest.fixture(scope="module")
def research_output(tmp_path_factory):
    if not os.path.isdir(RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    if not os.path.isfile(decomp_source.decompiled_path(DECOMP_DIRECTORY, retail_layout.DECOMP_PREFIX)):
        pytest.skip("RRK decomp output is not present")
    output_directory = str(tmp_path_factory.mktemp("rrk_research"))
    return research.run(RETAIL_ROOT, DECOMP_DIRECTORY, output_directory), output_directory


def read_output(research_output, file_name):
    with open(os.path.join(research_output[1], file_name), "r", encoding="utf-8") as file_handle:
        return file_handle.read()


def test_retail_counts(research_output):
    result = research_output[0]
    assert len(result["units"]) == 43
    assert result["unreached"] == ["Common"]
    assert result["orphans"] == 92
    assert result["references"] == {"resources": 1940, "functions": 332, "unresolved": 16}
    assert result["hotspots"] == {"regions": 117, "sprites": 234}


def test_activity_sections(research_output):
    text = read_output(research_output, "scene_map.md")
    for unit in research_output[0]["units"]:
        assert f"## Scene {unit.name} " in text
    assert "- `signin` from " in text


def test_region_delegates(research_output):
    rows = [line for line in read_output(research_output, "hotspot_tables.md").split("\n") if line.startswith("| (")]
    assert sum(1 for row in rows if row.endswith("| none |")) == 7
    assert any("(95, 49, 500, 73)" in row and "mouse_down `FUN_00464950`" in row for row in rows)
