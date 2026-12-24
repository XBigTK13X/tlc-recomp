import os

import pytest

from pipeline.games.rrf.research import __main__ as research, retail_layout
from pipeline.tlc.research import decomp_source, machine_values as values, scene_brief
from pipeline.tlc.research.labels import spans

REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RETAIL_ROOT = os.path.join(REPOSITORY_ROOT, "airef", "games", "rrf")
DECOMP_DIRECTORY = os.path.join(REPOSITORY_ROOT, "work", "decomp", "rrf")


def test_value_arithmetic():
    index = values.counted(0, 1, 4)
    assert values.shift(values.scale(index, 3), 7) == values.counted(7, 3, 4)
    assert values.add(values.UNKNOWN, values.constant(500)) == frozenset(((values.RANGE, 500, 1, None),))
    assert values.substitute(values.shift(values.argument(1), 5), [values.UNKNOWN, values.constant(20)]) == values.constant(25)
    assert values.constant_of(values.join(values.constant(1), values.constant(2))) is None


def test_spans():
    assert spans({5, 1, 2, 3}) == "1..3, 5"
    assert spans(set()) == "none"


@pytest.fixture(scope="module")
def research_output(tmp_path_factory):
    if not os.path.isdir(RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    if not os.path.isfile(decomp_source.decompiled_path(DECOMP_DIRECTORY, retail_layout.DECOMP_PREFIX)):
        pytest.skip("RRF decomp output is not present")
    output_directory = str(tmp_path_factory.mktemp("rrf_research"))
    return research.run(RETAIL_ROOT, DECOMP_DIRECTORY, output_directory), output_directory


def read_output(research_output, file_name):
    with open(os.path.join(research_output[1], file_name), "r", encoding="utf-8") as file_handle:
        return file_handle.read()


def expected_destinations():
    expected = {0: [1, 2], 1: [2], 2: [3, 21, 22], 3: [2, 4, 8, 12, 16, 20, 22], 20: [2, 3, 22], 21: [22]}
    for place in (4, 8, 12, 16):
        inside, first, second = place + 1, place + 2, place + 3
        expected[place] = [2, 3, inside, 22]
        expected[inside] = [2, 3, first, second, 22]
        expected[first] = expected[second] = [2, 3, inside, 21, 22]
    return expected


def test_retail_counts(research_output):
    result = research_output[0]
    assert len(result["units"]) == 1 + len(retail_layout.STATE_FUNCTIONS) + len(retail_layout.OVERLAY_FUNCTIONS)
    assert result["references"] == {
        "sites": 1150,
        "used": 3414,
        "exact": 1482,
        "inferred": 1533,
        "not_reached": 399,
        "unresolved_sites": 7,
        "movies": 35,
    }
    assert result["regions"] == {"regions": 146, "fixed": 120, "outside": 0}
    assert result["scenes"] == {"fragments": 3, "outside": 5}


def test_destinations_match_the_engine_map(research_output):
    assert research_output[0]["destinations"] == expected_destinations()


def test_every_id_and_movie_is_accounted_for(research_output):
    result = research_output[0]
    text = read_output(research_output, "scene_map.md")
    blocks = text.split("## Id Blocks\n", 1)[1].split("\n## ", 1)[0]
    rows = [row.split("|") for row in blocks.split("\n") if row.startswith("| ") and row[2].isdigit()]
    assert {int(row[1].split("..")[0]) // 100 for row in rows} == {number // 100 for number in result["used_ids"]}
    assert sum(int(row[3]) for row in rows) == len(result["used_ids"])
    for row in rows:
        assert int(row[3]) == int(row[4]) + int(row[5]) + int(row[6])
    unreached = text.split("## Not Reached\n", 1)[1].split("\n## ", 1)[0]
    listed = set()
    for line in unreached.split("\n"):
        if line.startswith("- "):
            ends = line[2:].split(" ", 1)[0].split("..")
            listed.update(range(int(ends[0]), int(ends[-1]) + 1))
    assert listed == result["unreached_ids"]
    assert result["unreached_movies"] == []


def test_scene_sections_feed_the_shared_brief(research_output):
    scenes = read_output(research_output, "scene_map.md")
    hotspots = read_output(research_output, "hotspot_tables.md")
    for unit in research_output[0]["units"]:
        summary, rows = scene_brief.scene_summary_and_rows(scene_brief.scene_section(scenes, unit.name))
        assert summary
        assert len(rows) == len(unit.depths)
    for state in retail_layout.IDLE_STATES:
        assert scene_brief.hotspot_sections(hotspots, f"state_{state:02d}"), state
