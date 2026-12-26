import pytest

from pipeline.games.rrs import runway_tables
from pipeline.games.rrs.table_readers import DataTableError
from pipeline.tests import rrs_runway_image
from pipeline.tests import rrs_shell_image as fake
from pipeline.tests.test_rrs_data_tables import build, dialogs, loaded


def test_runway(loaded, dialogs):
    runway = build(loaded)["runway"]
    assert len(runway["runs"]) == 12
    assert runway["runs"][0] == {
        "steps_per_second": 6,
        "fitting": [0],
        "wrong": [8],
        "falls": 0,
        "barriers": 0,
        "obstacle_lanes": [],
    }
    last = runway["runs"][11]
    assert (last["fitting"], last["wrong"], last["falls"], last["barriers"]) == ([1, 2], [3], 2, 1)
    assert last["obstacle_lanes"] == [0, 2]
    assert [part["gap"] for part in runway["parts"]] == [16, 12, 10]
    assert runway["parts"][2] == {
        "background": "BEZEL:2704",
        "palette": "BEZEL:2704",
        "road": "BEZEL:2705",
        "music": "BEZEL:2712",
        "gap": 10,
        "length": 25,
    }
    assert len(runway["pictures"]) == 11
    assert runway["pictures"][10]["lanes"] == [
        {"sheet": "BEZEL:2770", "corner": [0, 90]},
        {"sheet": "BEZEL:2771", "corner": [70, 95]},
    ]
    assert runway["fall_lines"] == ["BEZEL:2780", "BEZEL:2781"]


@pytest.mark.parametrize(
    "kind, number, blob, message",
    [
        ("ASEQ", rrs_runway_image.FIRST_PICTURE, rrs_runway_image.object_sheet(31), "does not draw events 1 to 32"),
        ("ASEQ", rrs_runway_image.FIRST_PICTURE, rrs_runway_image.object_sheet(start=(1, 0)), "begin at its anchor"),
        ("ASEQ", rrs_runway_image.FIRST_ROAD, rrs_runway_image.road_sheet(11), "does not draw events 0 to 11"),
        ("COMB", rrs_runway_image.FIRST_ENTRANCE, rrs_runway_image.entrance_picture((3,)), "entrance of run 0 shows"),
    ],
)
def test_runway_rejects_resources(loaded, dialogs, kind, number, blob, message):
    loaded["resources"][kind][f"BEZEL:{number}"] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


@pytest.mark.parametrize(
    "writes, message",
    [
        ({runway_tables.RUN_TABLE_VA: fake.words(0)}, "run 0 has the counts"),
        ({runway_tables.RUN_TABLE_VA + 10: fake.words(1)}, "obstacle lanes 1 for 0 obstacles"),
        ({runway_tables.RUN_TABLE_VA + 22: fake.words(3)}, "obstacle lanes 3 for 3 obstacles"),
        ({runway_tables.OFFSET_TABLE_VA: fake.longs(1, 24, *[-1] * 6)}, "run 0 has the offsets"),
        ({runway_tables.OFFSET_TABLE_VA: fake.longs(27, 24, *[-1] * 6)}, "run 0 has the offsets"),
        ({runway_tables.OFFSET_TABLE_VA: fake.longs(24, 24, *[-1] * 6)}, "names a shape twice"),
        ({runway_tables.PART_LAST_RUNS[0][0] + 4: bytes([4])}, "parts end with the runs"),
        ({runway_tables.FIRST_PICTURES[0][0] + 1: fake.longs(1)}, "objects start at different numbers"),
        ({runway_tables.PART_GAPS[1][0]: bytes(6)}, "unexpected instruction"),
    ],
)
def test_runway_rejects_tables(loaded, dialogs, writes, message):
    with pytest.raises(DataTableError, match=message):
        build(loaded, writes=writes)
