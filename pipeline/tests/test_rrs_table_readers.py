import pytest

from pipeline.games.rrs import (
    board_tables,
    email_tables,
    data_tables,
    entrance_tables,
    journal_tables,
    mirror_tables,
    runway_tables,
    science_tables,
    shell_tables,
    skillway_tables,
    table_readers,
)
from pipeline.games.rrs.research import retail_layout
from pipeline.games.rrs.table_readers import DataTableError


def test_validation_finds_every_missing_kind():
    fields = {
        "sound": "WAVE",
        "lips": "LIPS",
        "composition": "COMB",
        "sequence": "ASEQ",
        "picture": "ASEQ",
        "text": "TEXT",
        "movie": "movies",
    }
    empty = {"resources": {}, "movies": {}}
    for name, kind in fields.items():
        found = table_readers.collect_keys({"a": [{name: "X:1"}, {f"{name}s": ["X:2", "X:3"]}]})
        assert found == {kind: {"X:1", "X:2", "X:3"}}
        with pytest.raises(DataTableError, match=f"1 {kind} missing"):
            data_tables.validate_against_resources({"a": [{name: "X:1"}], "ui_strings": {}}, empty)
    with pytest.raises(DataTableError, match="blank strings"):
        data_tables.validate_against_resources({"ui_strings": {"a": " "}}, empty)


def test_the_file_opened_first_wins():
    loaded = {"resources": {"WAVE": {"WORLD:5": b"", "BEZEL:5": b"", "WORLD:6": b"", "TURRET:6": b""}}}
    assert table_readers.resource_key(loaded, ("TURRET", "WORLD"), "WAVE", 5) == "BEZEL:5"
    assert table_readers.resource_key(loaded, ("TURRET", "WORLD"), "WAVE", 6) == "TURRET:6"


def test_file_lists_match_the_research_layout():
    assert table_readers.STARTUP_FILES == retail_layout.STARTUP_FILES
    files = {
        "SignIn": shell_tables.SIGN_IN_FILES,
        "Transition": shell_tables.TRANSITION_FILES,
        "World": entrance_tables.WORLD_FILES,
        "RunwayEntrance": entrance_tables.RUNWAY_FILES,
        "SkillwayEntrance": entrance_tables.SKILLWAY_FILES,
        "SkillWay": skillway_tables.FILES,
        "Mirror": mirror_tables.FILES,
        "MirrorFact": mirror_tables.FILES,
        "Runway": runway_tables.FILES,
        "Science": science_tables.FILES,
        "Writing": journal_tables.FILES,
        "EMail": email_tables.FILES,
        "Progress": board_tables.PROGRESS_FILES,
    }
    assert files == {name: retail_layout.SCREEN_FILES[name] for name in files}
