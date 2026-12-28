import io
import json
import os
import zipfile

from PIL import Image

from pipeline.tests import fixture_pack
from pipeline.tlc import pack_writer


def test_fixture_registry_and_packs(tmp_path):
    registry_path = fixture_pack.write_fixture_registry(str(tmp_path))
    with open(registry_path, "r", encoding="utf-8") as handle:
        registry = json.load(handle)
    assert registry["format_version"] == 1
    game_ids = [entry.get("game_id") for entry in registry["games"]]
    assert game_ids == [fixture_pack.FIXTURE_GAME_ID, fixture_pack.STALE_GAME_ID, fixture_pack.ORPHAN_GAME_ID, ""]
    good_pack = registry["games"][0]["pack"]
    assert os.path.isabs(good_pack)
    with zipfile.ZipFile(good_pack) as archive:
        manifest = json.loads(archive.read("manifest.json"))
        assert manifest["format_version"] == pack_writer.FORMAT_VERSION
        assert manifest["game_id"] == fixture_pack.FIXTURE_GAME_ID
        assert len(archive.read("palettes/1.pal")) == 768
        with Image.open(io.BytesIO(archive.read("backgrounds/FIXTURE_256/1.png"))) as image:
            assert image.mode == "L"
            assert image.size == (fixture_pack.FIXTURE_BACKGROUND_WIDTH, fixture_pack.FIXTURE_BACKGROUND_HEIGHT)
            assert image.tobytes() == fixture_pack.fixture_background_indices()
        for resource_id in fixture_pack.FIXTURE_TONES:
            assert archive.read(f"sounds/FIXTURE_256/{resource_id}.ogg").startswith(b"OggS")
    with zipfile.ZipFile(registry["games"][1]["pack"]) as archive:
        assert json.loads(archive.read("manifest.json"))["format_version"] != pack_writer.FORMAT_VERSION
