import hashlib
import json
import os
import zipfile

import pytest

from pipeline.games.rr2 import extract
from pipeline.tlc import pack_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR2_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr2d")

EXPECTED_COUNTS = {
    "palettes": 20,
    "backgrounds": 18,
    "sheets": 384,
    "sounds": 3513,
    "fonts": 6,
    "texts": 2,
    "tables": 1,
    "sound_formats": {"11000Hz_8bit_1ch": 1, "22050Hz_8bit_1ch": 3511, "22254Hz_8bit_1ch": 1},
}


def sha256_of(path):
    with open(path, "rb") as file_handle:
        return hashlib.sha256(file_handle.read()).hexdigest()


@pytest.fixture(scope="module")
def rr2_built_pack(tmp_path_factory):
    if not os.path.isdir(RR2_RETAIL_ROOT):
        pytest.skip("RR2 retail files not present")
    pack_path = os.path.join(str(tmp_path_factory.mktemp("rr2_pack")), "rr2.tlczip")
    counts = extract.extract(RR2_RETAIL_ROOT, pack_path, None)
    return {"pack_path": pack_path, "counts": counts}


def test_counts(rr2_built_pack):
    assert rr2_built_pack["counts"] == EXPECTED_COUNTS


def test_manifest_and_layout(rr2_built_pack):
    with zipfile.ZipFile(rr2_built_pack["pack_path"]) as archive:
        names = set(archive.namelist())
        manifest = json.loads(archive.read("manifest.json"))
        tables = json.loads(archive.read("data/tables.json"))
        sound_names = [name for name in names if name.startswith("sounds/")]
        assert all(name.endswith(".ogg") and archive.read(name).startswith(b"OggS") for name in sound_names)
    assert manifest["format_version"] == pack_writer.VORBIS_FORMAT_VERSION
    assert manifest["sound_encoding"]["codec"] == "vorbis"
    assert manifest["sound_encoding"]["quality"] == 3
    assert manifest["sound_encoding"]["encoder_version"]
    assert manifest["game_id"] == extract.GAME_ID
    assert manifest["counts"] == EXPECTED_COUNTS
    assert manifest["retail_version_text"].startswith("Copyright")
    assert len(manifest["retail_hashes"]) == len(extract.fingerprint.REQUIRED_FILES)
    assert sum(1 for name in names if name.startswith("palettes/")) == EXPECTED_COUNTS["palettes"]
    assert sum(1 for name in names if name.startswith("sounds/")) == EXPECTED_COUNTS["sounds"]
    assert "palettes/9103.pal" in names
    assert "sounds/TITLESND/500.ogg" in names
    assert "word_mine_legal_words" in tables


def test_extract_is_deterministic(rr2_built_pack, tmp_path):
    second_path = os.path.join(str(tmp_path), "rr2.tlczip")
    extract.extract(RR2_RETAIL_ROOT, second_path, None)
    assert sha256_of(second_path) == sha256_of(rr2_built_pack["pack_path"])


def test_version_text_joins_copyright_and_version():
    texts = {"FONT:50": "Made by someone V 2.3", "FONT:51": "Copyright line "}
    assert extract.retail_version_text(texts) == "Copyright line V 2.3"
    with pytest.raises(extract.VersionTextError):
        extract.retail_version_text({"FONT:50": "no version", "FONT:51": "Copyright line"})


def test_palette_ids_must_be_unique():
    with pytest.raises(extract.PaletteIdCollisionError):
        extract.require_unique_palette_ids(["WM:9000", "VP:9000"])
    extract.require_unique_palette_ids(["WM:11000", "VP:9000"])
