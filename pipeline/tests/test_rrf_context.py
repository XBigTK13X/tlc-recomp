from pipeline.games.rrf.research import retail_layout
from pipeline.games.rrf.research.context_areas import CONTEXT
from pipeline.tlc.research import scene_brief


def test_every_state_and_overlay_has_one_brief():
    units = {f"state_{state:02d}" for state in retail_layout.STATE_FUNCTIONS} - {"state_01"}
    units |= set(retail_layout.OVERLAY_FUNCTIONS)
    scenes = [entry["scene"].removesuffix(scene_brief.FULL_UNIT_SUFFIX) for entry in CONTEXT["briefs"] if entry["scene"]]
    assert sorted(scenes) == sorted(units)
    names = [entry["name"] for entry in CONTEXT["briefs"]]
    assert len(names) == len(set(names))


def test_full_unit_index_keeps_deep_functions():
    rows = [("deep", 3, 1)]
    function = type("Function", (), {"address": 1, "lines": [(10, "body")]})()
    assert any("`deep`" in line for line in scene_brief.function_index({"deep": function}, {}, rows, None))
    assert not any("`deep`" in line for line in scene_brief.function_index({"deep": function}, {}, rows, scene_brief.MAX_SCENE_DEPTH))
