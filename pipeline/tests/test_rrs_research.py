import os

import pytest

from pipeline.games.rrs.research import __main__ as research, retail_layout
from pipeline.tlc.research import decomp_source, scene_brief

REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RETAIL_ROOT = os.path.join(REPOSITORY_ROOT, "airef", "games", "rrs")
DECOMP_DIRECTORY = os.path.join(REPOSITORY_ROOT, "work", "decomp", "rrs")
DIRECT_DESTINATIONS = {
    "Shell": [3, 6, 7, 9, 11, 16, 18],
    "Tower": [1, 2, 4, 11],
    "RunwayEntrance": [8],
    "Runway": [5],
    "SkillwayEntrance": [10],
    "SkillWay": [5],
    "Activity": [4, 5, 12, 13, 15, 18],
    "Science": [11],
    "EMail": [11],
    "Writing": [11],
    "Mirror": [5, 17],
    "MirrorFact": [16],
    "PopOption": [4],
}


@pytest.fixture(scope="module")
def research_output(tmp_path_factory):
    if not os.path.isdir(RETAIL_ROOT):
        pytest.skip("RRS retail files are not present")
    if not os.path.isfile(decomp_source.decompiled_path(DECOMP_DIRECTORY, retail_layout.DECOMP_PREFIX)):
        pytest.skip("RRS decomp output is not present")
    output_directory = str(tmp_path_factory.mktemp("rrs_research"))
    return research.run(RETAIL_ROOT, DECOMP_DIRECTORY, output_directory), output_directory


def read_output(research_output, file_name):
    with open(os.path.join(research_output[1], file_name), "r", encoding="utf-8") as file_handle:
        return file_handle.read()


def test_retail_counts(research_output):
    result = research_output[0]
    assert len(result["units"]) == 1 + len(retail_layout.SCREEN_CLASSES) + len(retail_layout.OVERLAY_FUNCTIONS)
    assert result["references"] == {
        "resources": 3191,
        "exact": 1224,
        "leads": 1489,
        "not_reached": 478,
        "shadowed": 54,
        "unresolved_sites": 104,
        "movies": 6,
    }
    assert result["regions"] == {"composition_regions": 1292, "without_scene": 0, "hotspots": 8, "outside": 1}
    assert result["scenes"] == {"fragments": 199, "outside": 265}
    assert result["classes"] == {"classes": 91, "methods": 1394}


def test_destinations_match_the_engine_map(research_output):
    found = research_output[0]["destinations"]
    assert {name: states for name, (states, _in_order) in found.items() if states} == DIRECT_DESTINATIONS
    assert {name for name, (_states, in_order) in found.items() if in_order} == {"SignIn", "Progress", "World", "Activity"}


def test_handlers_include_every_idle_timer(research_output):
    links = research_output[0]["links"]
    for name, (starter, _ticks) in retail_layout.IDLE_TICKS.items():
        assert [link for link in links[starter] if link.role == "timer"], name


def test_every_file_and_movie_is_accounted_for(research_output):
    references = research_output[0]["all_references"]
    text = read_output(research_output, "scene_map.md")
    assert references.exact | references.leads | references.unreached == references.all_keys
    assert not references.exact & references.leads
    table = text.split("## Files\n", 1)[1].split("\n## ", 1)[0]
    rows = [[cell.strip() for cell in row.split("|")] for row in table.split("\n") if row.startswith("| ")][1:]
    rows = [row for row in rows if row[3].isdigit()]
    assert {row[1] for row in rows} == {key.split(":")[0] for _type_name, key in references.all_keys}
    assert sum(int(row[3]) for row in rows) == len(references.all_keys)
    unreached = text.split("## Not Reached\n", 1)[1].split("\n## ", 1)[0]
    for type_name, key in references.unreached:
        assert f"- {type_name}: " in unreached
        assert f"{key.split(':')[0]}: " in unreached
    assert references.unreached_movies() == []


def test_scene_sections_feed_the_shared_brief(research_output):
    scenes = read_output(research_output, "scene_map.md")
    hotspots = read_output(research_output, "hotspot_tables.md")
    for unit in research_output[0]["units"]:
        summary, rows = scene_brief.scene_summary_and_rows(scene_brief.scene_section(scenes, unit.name))
        assert summary
        assert len(rows) == len(unit.depths)
    for name in ("SignIn", "World", "SkillWay", "Activity", "Science", "Writing", "EMail", "Mirror"):
        assert scene_brief.hotspot_sections(hotspots, name), name
