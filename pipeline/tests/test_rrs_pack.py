import json
import os
import zipfile

import pytest

from pipeline.games.rrs import extract, fingerprint, pack_entries
from pipeline.tlc import movie, pack_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRS_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrs")
SKIPPED_RESOURCES = {"EXE cursor groups other than 1128": "never shown by the game"}

EXPECTED_COUNTS = {
    "backgrounds": 313,
    "palettes": 287,
    "sheets": 453,
    "compositions": 309,
    "sounds": 1040,
    "lips": 761,
    "fonts": 4,
    "texts": 24,
    "cursors": 1,
    "movies": 6,
}


def test_screen_palettes_keep_the_sign_in_slots_except_on_sign_in():
    parsed = {pack_entries.SIGN_IN_PALETTE_KEY: ["sign in"] * 256, "WORLD:2020": ["screen"] * 256}
    realized = pack_entries.screen_palettes(parsed)
    assert realized[pack_entries.SIGN_IN_PALETTE_KEY] == ["sign in"] * 256
    assert realized["WORLD:2020"][0] == "sign in"
    assert realized["WORLD:2020"][100] == "screen"


def test_composition_files_follow_the_open_order():
    assert pack_entries.composition_files("BEZEL") == ("SAMSPCH", "SAMANIM", "BEZEL", "BEZSPCH")
    assert pack_entries.composition_files("WORLD")[4:] == ("TURRET", "DUNSPCH", "WORLD")
    assert pack_entries.composition_files("SW07")[4:] == ("SAMSWSP", "SWDATA", "SW07")


@pytest.fixture(scope="module")
def built_pack(tmp_path_factory):
    if not os.path.isdir(RRS_RETAIL_ROOT):
        pytest.skip("RRS retail files are not present")
    try:
        movie.require_tools()
    except movie.MovieError:
        pytest.skip("ffmpeg with libtheora and libvorbis is not present")
    directory = str(tmp_path_factory.mktemp("rrs_pack"))
    pack_path = os.path.join(directory, "rrs.tlczip")
    catalog_dir = os.path.join(directory, "catalog")
    counts = extract.extract(RRS_RETAIL_ROOT, pack_path, catalog_dir)
    loaded = extract.load(RRS_RETAIL_ROOT)
    return {"path": pack_path, "counts": counts, "loaded": loaded, "catalog": catalog_dir}


def read_json(archive, entry):
    return json.loads(archive.read(entry))


@pytest.mark.slow
def test_counts_match_the_retail_totals(built_pack):
    assert built_pack["counts"] == EXPECTED_COUNTS


@pytest.mark.slow
def test_sounds_are_vorbis(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        manifest = read_json(archive, "manifest.json")
        sound_names = [name for name in archive.namelist() if name.startswith("sounds/")]
        assert all(name.endswith(".ogg") and archive.read(name).startswith(b"OggS") for name in sound_names)
    assert manifest["format_version"] == pack_writer.FORMAT_VERSION
    assert manifest["sound_encoding"]["quality"] == 3


@pytest.mark.slow
def test_every_loaded_resource_and_movie_has_a_pack_entry(built_pack):
    loaded = built_pack["loaded"]
    with zipfile.ZipFile(built_pack["path"]) as archive:
        names = set(archive.namelist())
        documents = {
            "COMB": read_json(archive, "data/compositions.json"),
            "LIPS": read_json(archive, "data/lips.json"),
            "TEXT": read_json(archive, "data/texts.json"),
        }
    entry_kinds = {"RRGB": (("palettes", "pal"),), "WAVE": (("sounds", "ogg"),), "NFNT": (("fonts", "json"),)}
    entry_kinds["ASEQ"] = (("sheets", "json"), ("backgrounds", "png"))
    assert set(loaded["resources"]) == set(documents) | set(entry_kinds)
    for type_name, entries in loaded["resources"].items():
        for key in entries:
            if type_name in documents:
                assert key in documents[type_name], (type_name, key)
                continue
            paths = [pack_entries.entry_path(folder, key, extension) for folder, extension in entry_kinds[type_name]]
            assert any(path in names for path in paths), (type_name, key)
    for stem in loaded["movies"]:
        assert f"movies/{stem}.ogv" in names, stem
    assert pack_entries.entry_path("cursors", pack_entries.CURSOR_KEY, "png") in names


@pytest.mark.slow
def test_composition_references_resolve_to_pack_entries(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        names = set(archive.namelist())
        compositions = read_json(archive, "data/compositions.json")
    for key, composition in compositions.items():
        if composition["backdrop_key"]:
            assert pack_entries.entry_path("backgrounds", composition["backdrop_key"], "png") in names, key
            assert pack_entries.entry_path("palettes", composition["palette_key"], "pal") in names, key
        for row in composition["rows"]:
            if "key" in row:
                assert pack_entries.entry_path("sheets", row["key"], "json") in names, (key, row["number"])
            for entry in row["sounds"]:
                assert pack_entries.entry_path("sounds", entry["key"], "ogg") in names, (key, entry["sound"])


@pytest.mark.slow
def test_entries_are_stored_uncompressed_with_a_manifest(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        assert all(info.compress_type == zipfile.ZIP_STORED for info in archive.infolist())
        manifest = read_json(archive, "manifest.json")
        sheet = read_json(archive, "sheets/SAMANIM/15002.json")
    assert manifest["game_id"] == "rrs"
    assert manifest["counts"] == EXPECTED_COUNTS
    assert sorted(manifest["movies"]) == sorted(built_pack["loaded"]["movies"])
    assert set(manifest["retail_hashes"]) == set(fingerprint.REQUIRED_FILES)
    assert len(sheet["anchor"]) == 2
    assert sheet["frame_milliseconds"] > 0


@pytest.mark.slow
def test_catalog_has_key_lists_and_contact_sheets(built_pack):
    catalog_dir = built_pack["catalog"]
    containers = built_pack["loaded"]["containers"]
    for container in containers:
        assert os.path.isfile(os.path.join(catalog_dir, "keys", f"{container}.md")), container
    assert len(os.listdir(os.path.join(catalog_dir, "sheets"))) == EXPECTED_COUNTS["sheets"]
    assert len(os.listdir(os.path.join(catalog_dir, "backgrounds"))) == EXPECTED_COUNTS["backgrounds"]
