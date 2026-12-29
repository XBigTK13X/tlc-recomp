import json
import os
import types

from pipeline import build_config, build_portal, pack_cache
from pipeline.tests import fixture_pack


def fake_module(game_id, fails=False):
    def extract(retail_path, pack_path, catalog_dir):
        if fails:
            raise RuntimeError("retail copy unreadable")
        fixture_pack.write_fixture_pack(pack_path, game_id, 1)
        return {}

    return types.SimpleNamespace(GAME_ID=game_id, extract=extract)


def entry(game_id, enabled=True, retail_path="/retail"):
    return build_config.BuildEntry(game_id, game_id.title(), enabled, retail_path)


def make_portal(tmp_path, game_ids):
    portal_directory = os.path.join(str(tmp_path), "portal")
    for game_id in game_ids:
        os.makedirs(os.path.join(portal_directory, "game", game_id))
    output_directory = os.path.join(portal_directory, "retail")
    os.makedirs(output_directory)
    return portal_directory, output_directory


def test_builds_enabled_games_skips_others_and_deletes_stale_packs(tmp_path, capsys):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha", "broken", "nopath"])
    for stale_name in ["old.tlczip", "old.stamp", "beta.tlczip", "alpha.tlczip.partial"]:
        with open(os.path.join(output_directory, stale_name), "wb") as handle:
            handle.write(b"stale")
    modules = {"alpha": fake_module("alpha"), "broken": fake_module("broken", fails=True)}
    entries = [
        entry("alpha"),
        entry("beta", enabled=False),
        entry("nopath", retail_path=""),
        entry("nomodule"),
        entry("noportal"),
        entry("broken"),
    ]
    modules["noportal"] = fake_module("noportal")
    games, failures = build_portal.build(entries, output_directory, portal_directory, modules.get)
    output = capsys.readouterr().out
    assert "skip beta: disabled in build.json" in output
    assert "skip nopath: no retail_path" in output
    assert "skip nomodule: no pipeline module pipeline.games.nomodule" in output
    assert "skip noportal: no portal module folder game/noportal" in output
    assert "[1/2] alpha" in output
    assert "[2/2] broken" in output
    assert [game["game_id"] for game in games] == ["alpha"]
    assert failures == [("broken", "RuntimeError: retail copy unreadable")]
    assert sorted(os.listdir(output_directory)) == ["alpha.stamp", "alpha.tlczip", "registry.json"]
    with open(os.path.join(output_directory, "registry.json"), encoding="utf-8") as handle:
        registry = json.load(handle)
    assert registry["format_version"] == 1
    assert registry["games"] == [
        {
            "game_id": "alpha",
            "title": "Alpha",
            "pack": "res://retail/alpha.tlczip",
            "module": "res://game/alpha/alpha_module.gd",
            "retail_version_text": "synthetic fixture",
        }
    ]


def test_soundfont_path_reaches_the_extractor(tmp_path):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha"])
    received = []

    def extract(retail_path, pack_path, catalog_dir, soundfont_path=""):
        received.append(soundfont_path)
        fixture_pack.write_fixture_pack(pack_path, "alpha", 1)

    module = types.SimpleNamespace(GAME_ID="alpha", extract=extract)
    entries = [build_config.BuildEntry("alpha", "Alpha", True, "/retail", "/general.sf2")]
    build_portal.build(entries, output_directory, portal_directory, {"alpha": module}.get)
    assert received == ["/general.sf2"]


def test_font_path_reaches_the_extractor(tmp_path):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha"])
    received = []

    def extract(retail_path, pack_path, catalog_dir, font_path=""):
        received.append(font_path)
        fixture_pack.write_fixture_pack(pack_path, "alpha", 1)

    module = types.SimpleNamespace(GAME_ID="alpha", extract=extract)
    entries = [build_config.BuildEntry("alpha", "Alpha", True, "/retail", "", "/serif.ttf")]
    build_portal.build(entries, output_directory, portal_directory, {"alpha": module}.get)
    assert received == ["/serif.ttf"]


def test_no_enabled_games_writes_empty_registry(tmp_path):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha"])
    with open(os.path.join(output_directory, "alpha.tlczip"), "wb") as handle:
        handle.write(b"old")
    games, failures = build_portal.build([entry("alpha", enabled=False)], output_directory, portal_directory, {}.get)
    assert games == [] and failures == []
    assert os.listdir(output_directory) == ["registry.json"]


def test_real_pipeline_module_lookup():
    assert build_portal.load_pipeline_module("rr1").GAME_ID == "rr1"
    assert build_portal.load_pipeline_module("missing_game") is None


def test_module_without_extract_is_skipped(tmp_path):
    portal_directory, _output_directory = make_portal(tmp_path, ["loader_only"])
    pipeline_module = types.SimpleNamespace(GAME_ID="loader_only")
    reason = build_portal.skip_reason(entry("loader_only"), pipeline_module, portal_directory)
    assert "no extract" in reason


def test_extraction_reasons_follow_registry_and_packs(tmp_path):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha", "gamma"])
    modules = {"alpha": fake_module("alpha"), "gamma": fake_module("gamma"), "noportal": fake_module("noportal")}
    entries = [entry("alpha"), entry("gamma"), entry("beta", enabled=False), entry("noportal")]
    assert build_portal.extraction_reasons(entries, output_directory, portal_directory, modules.get) == ["no registry.json"]
    build_portal.build([entries[0]], output_directory, portal_directory, modules.get)
    assert build_portal.extraction_reasons(entries, output_directory, portal_directory, modules.get) == [
        "gamma is not in registry.json"
    ]
    build_portal.build(entries[:2], output_directory, portal_directory, modules.get)
    assert build_portal.extraction_reasons(entries, output_directory, portal_directory, modules.get) == []
    os.remove(os.path.join(output_directory, "gamma.tlczip"))
    assert build_portal.extraction_reasons(entries, output_directory, portal_directory, modules.get) == [
        "gamma.tlczip is missing"
    ]


def test_packs_are_extracted_again_only_when_their_inputs_change(tmp_path, monkeypatch):
    portal_directory, output_directory = make_portal(tmp_path, ["alpha"])
    pipeline_directory = os.path.join(str(tmp_path), "pipeline")
    retail_directory = os.path.join(str(tmp_path), "retail_copy")
    code_path = os.path.join(pipeline_directory, "games", "alpha", "research", "layout.py")
    retail_path = os.path.join(retail_directory, "GAME.DAT")
    font_path = os.path.join(str(tmp_path), "serif.ttf")
    pack_path = os.path.join(output_directory, "alpha.tlczip")

    def write(path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)

    for path in [code_path, retail_path, font_path]:
        write(path, "first")
    original_stamp = pack_cache.input_stamp
    monkeypatch.setattr(pack_cache, "input_stamp", lambda entry: original_stamp(entry, pipeline_directory))
    extracted = []

    def extract(retail_path, pack_path, catalog_dir, font_path=""):
        extracted.append(pack_path)
        fixture_pack.write_fixture_pack(pack_path, "alpha", 1)

    module = types.SimpleNamespace(GAME_ID="alpha", extract=extract)
    entries = [build_config.BuildEntry("alpha", "Alpha", True, retail_directory, "", font_path)]

    def extractions(rebuild=False):
        extracted.clear()
        games, failures = build_portal.build(entries, output_directory, portal_directory, {"alpha": module}.get, rebuild)
        assert [game["game_id"] for game in games] == ["alpha"] and failures == []
        return len(extracted)

    counts = {"first": extractions(), "unchanged": extractions(), "rebuild flag": extractions(True)}
    for label, path in {"code": code_path, "retail": retail_path, "font": font_path, "pack": pack_path}.items():
        write(path, "second version")
        counts[label] = extractions()
        counts[label + " settled"] = extractions()
    expected = {label: 0 if label == "unchanged" or label.endswith("settled") else 1 for label in counts}
    assert counts == expected
