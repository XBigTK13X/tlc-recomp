import json
import os

import pytest

from pipeline import build_config

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def game(game_id, enabled=True, retail_path="retail/game", title="A Game"):
    return {"game_id": game_id, "title": title, "enabled": enabled, "retail_path": retail_path}


def write_config(directory, document):
    path = os.path.join(str(directory), build_config.BUILD_CONFIG_NAME)
    with open(path, "w", encoding="utf-8") as handle:
        if isinstance(document, str):
            handle.write(document)
        else:
            json.dump(document, handle, indent=2)
    return path


def test_valid_config_returns_typed_entries(tmp_path):
    path = write_config(
        tmp_path,
        {"games": [game("alpha"), game("beta", enabled=False, retail_path=""), game("gamma", retail_path="/mnt/gamma.iso")]},
    )
    entries = build_config.parse(path)
    assert [entry.game_id for entry in entries] == ["alpha", "beta", "gamma"]
    assert [entry.enabled for entry in entries] == [True, False, True]
    assert entries[0].retail_path == os.path.join(str(tmp_path), "retail", "game")
    assert entries[1].retail_path == ""
    assert entries[2].retail_path == "/mnt/gamma.iso"
    assert [entry.game_id for entry in build_config.enabled_entries(entries)] == ["alpha", "gamma"]


def test_paths_resolve_against_given_repo_root(tmp_path):
    path = write_config(tmp_path, {"games": [game("alpha")]})
    assert build_config.parse(path, repo_root="/repo")[0].retail_path == "/repo/retail/game"


def test_missing_file_points_at_example(tmp_path):
    with pytest.raises(build_config.BuildConfigError, match=r"Copy example-build\.json to build\.json"):
        build_config.parse(os.path.join(str(tmp_path), "build.json"))


def test_syntax_error_names_line(tmp_path):
    path = write_config(tmp_path, '{\n  "games": [\n    {"game_id": "alpha",}\n  ]\n}\n')
    with pytest.raises(build_config.BuildConfigError, match=r"build\.json:3:"):
        build_config.parse(path)


def test_missing_key_names_entry(tmp_path):
    entry = game("alpha")
    del entry["retail_path"]
    path = write_config(tmp_path, {"games": [entry]})
    with pytest.raises(build_config.BuildConfigError, match=r"games\[0\] is missing retail_path"):
        build_config.parse(path)


def test_unknown_key_is_rejected(tmp_path):
    entry = game("alpha")
    entry["enable"] = True
    path = write_config(tmp_path, {"games": [entry]})
    with pytest.raises(build_config.BuildConfigError, match=r"games\[0\] has unknown keys enable"):
        build_config.parse(path)


def test_enabled_must_be_boolean(tmp_path):
    path = write_config(tmp_path, {"games": [game("alpha"), game("beta", enabled="yes")]})
    with pytest.raises(build_config.BuildConfigError, match=r"games\[1\]\.enabled must be true or false"):
        build_config.parse(path)


def test_bad_game_id_is_rejected(tmp_path):
    path = write_config(tmp_path, {"games": [game("Alpha Game")]})
    with pytest.raises(build_config.BuildConfigError, match=r"games\[0\]\.game_id must match"):
        build_config.parse(path)


def test_duplicate_game_id_names_both_entries(tmp_path):
    path = write_config(tmp_path, {"games": [game("alpha"), game("alpha", enabled=False)]})
    with pytest.raises(build_config.BuildConfigError, match=r"games\[1\] repeats game_id alpha from games\[0\]"):
        build_config.parse(path)


def test_example_config_enables_rr1_rr2_rr3_rrk_rrf_and_rrs():
    path = os.path.join(REPO_ROOT, build_config.EXAMPLE_CONFIG_NAME)
    entries = build_config.parse(path)
    assert [entry.game_id for entry in build_config.enabled_entries(entries)] == ["rr1", "rr2", "rr3", "rrk", "rrf", "rrs"]


def test_soundfont_path_is_optional_and_resolved(tmp_path):
    with_soundfont = game("beta")
    with_soundfont["soundfont_path"] = "fonts/general.sf2"
    path = os.path.join(str(tmp_path), "build.json")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump({"games": [game("alpha"), with_soundfont]}, handle)
    entries = build_config.parse(path, repo_root="/repo")
    assert entries[0].soundfont_path == ""
    assert entries[1].soundfont_path == "/repo/fonts/general.sf2"


def test_font_path_is_optional_and_resolved(tmp_path):
    with_font = game("beta")
    with_font["font_path"] = "fonts/serif.ttf"
    path = os.path.join(str(tmp_path), "build.json")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump({"games": [game("alpha"), with_font]}, handle)
    entries = build_config.parse(path, repo_root="/repo")
    assert entries[0].font_path == ""
    assert entries[1].font_path == "/repo/fonts/serif.ttf"
