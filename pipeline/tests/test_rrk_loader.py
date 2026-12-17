import os
from io import BytesIO

import pycdlib
import pytest

from pipeline.games.rrk import extract, fingerprint, libraries
from pipeline.tests import compound_builder
from pipeline.tlc.compound_file import CompoundFile, CompoundFileError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")

KINDS = ("ANI", "BCK", "SND", "STR", "CUR")
EXPECTED_COUNTS = """
BirdRide 1 2 0 0 0
Closing 33 22 51 0 0
Common 4 1 103 0 11
Exit 2 0 1 0 0
Intro 46 9 51 0 0
Items 2 1 1 0 0
JukeBox 9 2 21 0 0
LevelSet 9 0 2 0 0
P2DCut 1 1 3 0 0
Path1A 2 1 3 0 0
Path1B 10 1 27 0 0
Path1C 22 4 24 0 0
Path1D 24 3 319 0 0
Path1E 18 1 94 0 0
Path2A 2 1 1 0 0
Path2B 13 1 21 0 0
Path2C 18 3 24 0 0
Path2D 19 2 148 0 0
Path2E 6 1 49 0 0
Path3A 1 1 1 0 0
Path3B 9 1 23 0 0
Path3C 25 3 28 0 0
Path3D 20 2 94 0 0
Path3E 13 4 74 0 0
Path4A 1 1 1 0 0
Path4B 15 1 27 0 0
Path4C 22 3 30 0 0
Path4D 14 2 334 0 0
Path4E 33 1 29 0 0
Path5A 1 1 1 0 0
Path5B 22 1 93 0 0
Path5C 17 3 29 0 0
Path5E 50 3 215 157 0
Pop 18 0 10 0 0
Practice 3 1 8 0 0
Progress 5 3 1 30 0
SigninDlg 1 0 0 0 0
SpikeArcade 5 0 2 1 0
path5d 43 3 188 0 0
signin 10 1 30 0 0
mainmenu 56 1 72 0 0
"""

HEADER = (
    "//WARNING\r\n\r\n// Animation\r\n#define ANI_FIRST\t\t1\t\t//First\r\n"
    "#define ANI_NESTED_ONE 2 //Group\\One\r\n// Sound\r\n#define SND_TONE 100001 //Tone\r\n"
    "#define STR_LINE_0 340001 //Line\\0.txt\r\n"
)


def synthetic_streams():
    return {
        "ResourceNames.H": HEADER.encode("latin-1"),
        "Animation/First/First.taf": b"first" * 2000,
        "Animation/First/Resource.trd": b"first descriptor",
        "Animation/Group/One/One.taf": b"nested",
        "Animation/Group/One/Resource.trd": b"nested descriptor",
        "Sound/Tone/Tone.wav": b"tone",
        "Sound/Tone/Resource.trd": b"tone descriptor",
        "String/Line/0.txt": b"text",
    }


@pytest.fixture(scope="module")
def rrk_loaded():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    return extract.load(RRK_RETAIL_ROOT)


def test_retail_counts(rrk_loaded):
    expected = {}
    for line in EXPECTED_COUNTS.split("\n"):
        if line:
            name, *counts = line.split()
            expected[name] = dict(zip(KINDS, map(int, counts)))
    actual = {}
    for name, library in rrk_loaded["libraries"].items():
        actual[name] = {kind: 0 for kind in KINDS}
        for kind, _resource_id in library["resources"]:
            actual[name][kind] += 1
    assert actual == expected
    totals = {kind: len(rrk_loaded["resources"][kind]) for kind in KINDS}
    assert totals == {"ANI": 625, "BCK": 92, "SND": 2233, "STR": 188, "CUR": 11}
    assert all(rrk_loaded["resources"][kind][key] for kind in KINDS for key in rrk_loaded["resources"][kind])


def test_compound_file_round_trip():
    streams = synthetic_streams()
    compound = CompoundFile(compound_builder.build(streams), "synthetic")
    assert sorted(compound.streams()) == sorted(streams)
    assert "Animation/Group/One" in compound.storages()
    for path, data in streams.items():
        assert compound.read(path) == data
    for missing in ("Animation/First/Other.taf", "Animation/First"):
        with pytest.raises(CompoundFileError, match=missing):
            compound.read(missing)
    with pytest.raises(CompoundFileError, match="garbage"):
        CompoundFile(b"x" * 2048, "garbage")


def test_header_parses():
    assert libraries.parse_header(HEADER, "synthetic") == [
        ("ANI", "FIRST", 1, "Animation/First"),
        ("ANI", "NESTED_ONE", 2, "Animation/Group/One"),
        ("SND", "TONE", 100001, "Sound/Tone"),
        ("STR", "LINE_0", 340001, "String/Line/0.txt"),
    ]
    for bad in ("#define ANI_A 1", "#define XYZ_A 1 //A", "#define ANI_A 1 //A\n#define ANI_B 1 //B"):
        with pytest.raises(libraries.LibraryError):
            libraries.parse_header(bad, "synthetic")


def test_library_parses():
    library = libraries.parse(compound_builder.build(synthetic_streams()), "synthetic")
    assert library["resources"][("ANI", 2)]["payload"] == b"nested"
    assert library["resources"][("SND", 100001)]["descriptor"] == b"tone descriptor"
    assert library["resources"][("STR", 340001)]["descriptor"] is None


@pytest.mark.parametrize(
    "removed, added, message",
    [
        (["Sound/Tone/Tone.wav", "Sound/Tone/Resource.trd"], [], "missing storage Sound/Tone"),
        ([], ["Sound/Extra/Extra.wav"], "no define names Sound/Extra"),
        ([], ["Sound/Tone/Second.wav"], "holds 2 payload streams"),
        (["Sound/Tone/Resource.trd"], [], "has no Resource.trd"),
    ],
)
def test_library_mismatches_fail(removed, added, message):
    streams = synthetic_streams()
    for path in removed:
        del streams[path]
    for path in added:
        streams[path] = b"extra"
    with pytest.raises(libraries.LibraryError, match=message):
        libraries.parse(compound_builder.build(streams), "synthetic")


def write_tree(root, skipped=""):
    for path in fingerprint.REQUIRED_FILES:
        if path == skipped:
            continue
        directory, file_name = path.split("/")
        os.makedirs(os.path.join(root, directory.lower()), exist_ok=True)
        with open(os.path.join(root, directory.lower(), file_name.upper()), "wb") as file_handle:
            file_handle.write(path.encode("ascii"))


def test_required_files():
    assert len(fingerprint.LIBRARY_FILES) == 41
    assert "LIBS/SpeechRec.trl" not in fingerprint.REQUIRED_FILES
    assert "TYPHOON/mainmenu.trl" in fingerprint.REQUIRED_FILES


def test_missing_library_is_named(tmp_path):
    write_tree(str(tmp_path), skipped="LIBS/Path3C.trl")
    with pytest.raises(fingerprint.RetailNotFoundError, match="LIBS/Path3C.trl"):
        fingerprint.open_source(str(tmp_path))
    assert fingerprint.locate(str(tmp_path)) is None


def test_complete_tree_reads_in_any_case(tmp_path):
    write_tree(str(tmp_path))
    source = fingerprint.open_source(str(tmp_path))
    assert source.read("LIBS/path5d.trl") == b"LIBS/path5d.trl"


def write_iso(iso_path, skipped=""):
    iso = pycdlib.PyCdlib()
    iso.new(joliet=3)
    iso.add_directory("/DISC", joliet_path="/disc")
    directories = {fingerprint.GAME_DIRECTORY: "D1", fingerprint.LIBRARY_DIRECTORY: "D2"}
    for directory, short_name in directories.items():
        iso.add_directory(f"/DISC/{short_name}", joliet_path=f"/disc/{directory}")
    for index, path in enumerate(fingerprint.REQUIRED_FILES):
        if path == skipped:
            continue
        directory, file_name = path.split("/")
        data = path.encode("ascii")
        iso_name = f"/DISC/{directories[directory]}/F{index}.BIN;1"
        iso.add_fp(BytesIO(data), len(data), iso_name, joliet_path=f"/disc/{directory}/{file_name}")
    iso.write(iso_path)
    iso.close()


def test_iso_tree(tmp_path):
    complete = os.path.join(str(tmp_path), "complete.iso")
    write_iso(complete)
    assert fingerprint.open_source(complete).read("LIBS/Common.trl") == b"LIBS/Common.trl"
    partial = os.path.join(str(tmp_path), "partial.iso")
    write_iso(partial, skipped="TYPHOON/surf.smk")
    with pytest.raises(fingerprint.RetailNotFoundError, match="TYPHOON/surf.smk"):
        fingerprint.open_source(partial)
