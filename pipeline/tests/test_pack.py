import hashlib
import io
import json
import os
import zipfile

from PIL import Image

from pipeline.games.rr1 import extract
from pipeline.tlc import animation_sheet, atlas, pack_writer


def sha256_of(path):
    with open(path, "rb") as file_handle:
        return hashlib.sha256(file_handle.read()).hexdigest()


def test_counts(rr1_built_pack):
    counts = rr1_built_pack["counts"]
    assert counts["palettes"] == 9
    assert counts["backgrounds"] == 9
    assert counts["sheets"] == 273
    assert counts["sounds"] == 879
    assert counts["fonts"] == 4
    assert counts["tables"] == 1


def test_entry_layout(rr1_built_pack):
    with zipfile.ZipFile(rr1_built_pack["pack_path"]) as archive:
        infos = archive.infolist()
        names = [info.filename for info in infos]
        assert names == sorted(names)
        for info in infos:
            assert info.date_time == pack_writer.FIXED_TIMESTAMP
            if info.filename.endswith((".png", ".ogg")):
                assert info.compress_type == zipfile.ZIP_STORED
            if info.filename.endswith(".json"):
                assert info.compress_type == zipfile.ZIP_DEFLATED
        prefixes = {}
        for name in names:
            prefixes[name.split("/")[0]] = prefixes.get(name.split("/")[0], 0) + 1
        assert prefixes == {
            "backgrounds": 9,
            "data": 1,
            "fonts": 8,
            "manifest.json": 1,
            "palettes": 9,
            "sheets": 546,
            "sounds": 879,
        }
        manifest = json.loads(archive.read("manifest.json"))
        assert manifest["format_version"] == pack_writer.VORBIS_FORMAT_VERSION
        assert manifest["sound_encoding"]["codec"] == "vorbis"
        assert manifest["sound_encoding"]["quality"] == 3
        assert manifest["sound_encoding"]["encoder_version"]
        sound_names = [name for name in names if name.startswith("sounds/")]
        assert all(name.endswith(".ogg") and archive.read(name).startswith(b"OggS") for name in sound_names)
        assert manifest["game_id"] == "rr1"
        assert manifest["retail_version_text"]
        assert len(manifest["retail_hashes"]) == 14
        assert manifest["counts"]["sound_formats"] == {"22050Hz_8bit_1ch": 876, "22254Hz_8bit_1ch": 3}
        assert all(len(archive.read(name)) == 768 for name in names if name.startswith("palettes/"))
        tables = json.loads(archive.read("data/tables.json"))
        assert sorted(tables) == ["slot_masks", "sort_tutorial", "sorter_masks", "train_tutorial", "word_picture_groups", "words"]


def test_extract_is_deterministic(rr1_built_pack, rr1_game_dir, tmp_path):
    second_path = os.path.join(str(tmp_path), "rr1.tlczip")
    extract.extract(os.path.dirname(rr1_game_dir), second_path, None)
    assert sha256_of(second_path) == sha256_of(rr1_built_pack["pack_path"])


def test_atlas_regions_reproduce_cels(rr1_built_pack, rr1_resources):
    with zipfile.ZipFile(rr1_built_pack["pack_path"]) as archive:
        checked = 0
        for key, blob in rr1_resources["ASEQ"].items():
            container, resource_id = key.split(":")
            document = json.loads(archive.read(f"sheets/{container}/{resource_id}.json"))
            with Image.open(io.BytesIO(archive.read(f"sheets/{container}/{resource_id}.png"))) as image:
                assert image.mode == "LA"
                assert image.size == (document["atlas_width"], document["atlas_height"])
                assert image.width <= atlas.MAX_ATLAS_WIDTH
                values = image.getchannel("L").tobytes()
                alpha = image.getchannel("A").tobytes()
            sheet = animation_sheet.parse(blob)
            assert document["tracks"] == sheet["tracks"]
            for cel, placement in zip(sheet["cels"], document["cels"]):
                region = (document["atlas_width"], placement["atlas_x"], placement["atlas_y"], cel["width"], cel["height"])
                assert atlas.extract_region(region[0], values, *region[1:]) == cel["indices"]
                assert atlas.extract_region(region[0], alpha, *region[1:]) == cel["alpha"]
                checked += 1
        assert checked == 2451


def test_atlas_packer_padding():
    width, height, positions = atlas.pack([(3, 2), (2, 2), (4, 1)], max_width=8)
    assert width == 8
    rectangles = [(x_value, y_value, x_value + size[0], y_value + size[1]) for (x_value, y_value), size in zip(positions, [(3, 2), (2, 2), (4, 1)])]
    for left in rectangles:
        assert left[0] >= 1 and left[1] >= 1 and left[2] <= width - 1 and left[3] <= height - 1
        for right in rectangles:
            if left is right:
                continue
            separated = left[2] + 1 <= right[0] or right[2] + 1 <= left[0] or left[3] + 1 <= right[1] or right[3] + 1 <= left[1]
            assert separated
