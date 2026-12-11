import os

import pytest

from pipeline.games.rr2 import extract, fingerprint

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR2_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr2d")

EXPECTED_CONTAINER_TYPES = {
    "RR2_256": {"ASEQ": 87, "PMAP": 5, "RRGB": 5},
    "RR2_SND": {"NFNT": 3, "SND": 551},
    "FONT": {"NFNT": 1, "TEXT": 2},
    "TITLESND": {"SND": 11},
    "RR2DLL": {"ASEQ": 13, "NFNT": 2, "PMAP": 2, "RRGB": 2},
    "RR2SOUND": {"SND": 35},
    "SIGNIN": {"ASEQ": 3},
    "MAINMENU": {"ASEQ": 16, "PMAP": 2, "RRGB": 2},
    "RR2POP": {"ASEQ": 65},
    "POPRR2": {"SND": 12},
    "POPUP": {"SND": 48},
    "WM": {"ASEQ": 106, "PMAP": 2, "RRGB": 2, "SND": 12, "LIPS": 2, "STRN": 1, "WMBW": 2, "WMGW": 3, "WMLF": 1},
    "WMSOUND1": {"SND": 640},
    "WMSOUND2": {"SND": 525},
    "VP": {"ASEQ": 29, "PMAP": 3, "RRGB": 5, "SND": 22, "WMGW": 5},
    "VPSOUND": {"SND": 694},
    "MATCH": {"ASEQ": 22, "PMAP": 2, "RRGB": 2, "SSTR": 1},
    "MATCHSFX": {"SND": 20},
    "MATCHSND": {"SND": 406},
    "DANCE": {"ASEQ": 43, "PMAP": 2, "RRGB": 2, "SSTR": 2},
    "DANCESFX": {"SND": 65},
    "DANCESND": {"SND": 472},
}


@pytest.fixture(scope="module")
def rr2_loaded():
    if not os.path.isdir(RR2_RETAIL_ROOT):
        pytest.skip("RR2 retail files not present")
    return extract.load(RR2_RETAIL_ROOT)


def test_container_files_match_inventory():
    names = [extract.container_name(file_name) for file_name in fingerprint.CONTAINER_FILES]
    assert sorted(names) == sorted(EXPECTED_CONTAINER_TYPES)


def test_per_container_type_counts(rr2_loaded):
    actual = {name: info["types"] for name, info in rr2_loaded["containers"].items()}
    assert actual == EXPECTED_CONTAINER_TYPES


def test_titlesnd_waves_load_as_snd(rr2_loaded):
    title_keys = [key for key in rr2_loaded["resources"]["SND"] if key.startswith("TITLESND:")]
    assert len(title_keys) == 11
    for key in title_keys:
        assert extract.is_wave(rr2_loaded["resources"]["SND"][key])


def test_resource_keys_cover_container_counts(rr2_loaded):
    expected_total = sum(sum(types.values()) for types in EXPECTED_CONTAINER_TYPES.values())
    actual_total = sum(len(entries) for entries in rr2_loaded["resources"].values())
    assert actual_total == expected_total


def test_missing_required_file_is_named(tmp_path):
    game_directory = os.path.join(str(tmp_path), "rr2cdwin")
    os.makedirs(game_directory)
    missing_name = "VPSOUND.DLL"
    for file_name in fingerprint.REQUIRED_FILES:
        if file_name == missing_name:
            continue
        with open(os.path.join(game_directory, file_name.lower()), "wb") as file_handle:
            file_handle.write(b"")
    with pytest.raises(fingerprint.RetailNotFoundError, match=missing_name):
        fingerprint.open_source(str(tmp_path))
    assert fingerprint.locate(str(tmp_path)) is None


def test_unnamed_types_other_than_wave_fail():
    parsed = {"types": {}, "unnamed": {200: {1: b"RIFF\x00\x00\x00\x00WAVE"}}}
    with pytest.raises(extract.UnknownResourceTypeError, match="200"):
        extract.named_types(parsed, "SYNTHETIC.DLL")


def test_non_wave_type_144_fails():
    parsed = {"types": {}, "unnamed": {extract.WAVE_TYPE_ID: {1: b"not a wave file"}}}
    with pytest.raises(extract.UnknownResourceTypeError, match="RIFF WAVE"):
        extract.named_types(parsed, "SYNTHETIC.DLL")
