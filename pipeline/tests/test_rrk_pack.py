import json
import os
import zipfile

import pytest

from pipeline import build_config
from pipeline.games.rrk import animations, extract, fingerprint, fonts, pack_entries
from pipeline.tlc import movie, pack_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
BUILD_JSON = os.path.join(REPO_ROOT, build_config.BUILD_CONFIG_NAME)
SKIPPED_RESOURCES = {}

EXPECTED_COUNTS = {
    "backgrounds": 92,
    "palettes": 92,
    "sheets": 625,
    "cursors": 11,
    "sounds": 2233,
    "texts": 188,
    "fonts": 1,
    "movies": 1,
}


def test_static_colors_fill_the_system_slots():
    palette = bytes([255, 0, 255]) * 256
    realized = pack_entries.display_palette(palette)
    assert len(realized) == 768
    assert realized[0:3] == b"\xff\xff\xff"
    assert realized[255 * 3 : 256 * 3] == b"\x00\x00\x00"
    assert realized[1 * 3 : 2 * 3] == bytes([0x80, 0, 0])
    assert realized[9 * 3 : 10 * 3] == bytes([0xA6, 0xCA, 0xF0])
    assert realized[246 * 3 : 247 * 3] == bytes([0xFF, 0xFB, 0xF0])
    assert realized[254 * 3 : 255 * 3] == bytes([0, 0xFF, 0xFF])
    assert realized[10 * 3 : 11 * 3] == bytes([255, 0, 255])
    assert realized[245 * 3 : 246 * 3] == bytes([255, 0, 255])


def test_cel_alpha_clears_the_key_index_only():
    assert pack_entries.cel_alpha(bytes([0, 1, 2, 1]), 1) == bytes([255, 0, 255, 0])
    assert pack_entries.cel_alpha(bytes([255, 1, 2, 255]), 255) == bytes([0, 255, 255, 0])


def test_transparent_index_is_the_first_frame_pixel_at_the_key_point():
    header = animations.Header([1, 1, 1, 0, 0, 0, 1, 1, 0, 2, 2, 8, 125, 0, 0, 0])
    descriptor = animations.Descriptor(animations.KIND_ANIMATION, header, "", "", [])
    frame = animations.Frame(2, 2, 0, bytes([1, 2, 3, 4]))
    assert animations.Animation(descriptor, b"", [frame]).transparent_index() == 4


def test_missing_font_is_named():
    with pytest.raises(fonts.FontError, match="font_path"):
        fonts.read("")
    with pytest.raises(fonts.FontError, match="does not exist"):
        fonts.read(os.path.join(REPO_ROOT, "work", "no-such-font.ttf"))


def test_non_font_file_is_rejected(tmp_path):
    path = os.path.join(str(tmp_path), "text.ttf")
    with open(path, "wb") as handle:
        handle.write(b"not a font")
    with pytest.raises(fonts.FontError, match="not a TrueType"):
        fonts.read(path)


def configured_font_path():
    if not os.path.isfile(BUILD_JSON):
        return ""
    return extract.configured_font(BUILD_JSON)


@pytest.fixture(scope="module")
def built_pack(tmp_path_factory):
    font_path = configured_font_path()
    if not os.path.isdir(RRK_RETAIL_ROOT) or not font_path or not os.path.isfile(font_path):
        pytest.skip("RRK retail files or the build.json font are not present")
    try:
        movie.require_tools()
    except movie.MovieError:
        pytest.skip("ffmpeg with libtheora and libvorbis is not present")
    directory = str(tmp_path_factory.mktemp("rrk_pack"))
    pack_path = os.path.join(directory, "rrk.tlczip")
    catalog_dir = os.path.join(directory, "catalog")
    counts = extract.extract(RRK_RETAIL_ROOT, pack_path, catalog_dir, font_path)
    loaded = extract.load(RRK_RETAIL_ROOT)
    return {"path": pack_path, "counts": counts, "loaded": loaded, "catalog": catalog_dir}


def test_counts_match_the_retail_totals(built_pack):
    counts = built_pack["counts"]
    for key, expected in EXPECTED_COUNTS.items():
        assert counts[key] == expected, key
    assert sum(counts["sound_formats"].values()) == EXPECTED_COUNTS["sounds"]


def test_every_loaded_resource_has_a_pack_entry(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        names = set(archive.namelist())
        texts = json.loads(archive.read("data/texts.json"))
        sounds = json.loads(archive.read("data/sounds.json"))
    resources = built_pack["loaded"]["resources"]
    folders = {"ANI": ("sheets", ("json", "png")), "CUR": ("cursors", ("json", "png")), "SND": ("sounds", ("ogg",)), "BCK": ("backgrounds", ("png",))}
    for kind, (folder, extensions) in folders.items():
        for key in resources[kind]:
            if (kind, key) in SKIPPED_RESOURCES:
                continue
            library_name, resource_id = key.split(":")
            for extension in extensions:
                assert f"{folder}/{library_name}/{resource_id}.{extension}" in names, (kind, key)
    for key in resources["BCK"]:
        library_name, resource_id = key.split(":")
        assert f"palettes/{library_name}/{resource_id}.pal" in names
    assert set(texts) == set(resources["STR"])
    assert set(sounds) == set(resources["SND"])
    for name in (fonts.PACK_ENTRY, extract.MOVIE_ENTRY, "data/tables.json", "manifest.json"):
        assert name in names


def test_entries_are_stored_uncompressed(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        assert {info.compress_type for info in archive.infolist()} == {zipfile.ZIP_STORED}


def test_vorbis_headers_carry_the_playback_rate(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        sounds = json.loads(archive.read("data/sounds.json"))
        differing = [key for key, entry in sounds.items() if entry["playback_rate"] != entry["wav_rate"]]
        assert differing
        key = differing[0]
        library_name, resource_id = key.split(":")
        ogg = archive.read(f"sounds/{library_name}/{resource_id}.ogg")
        manifest = json.loads(archive.read("manifest.json"))
        sound_names = [name for name in archive.namelist() if name.startswith("sounds/")]
    identification = ogg.index(b"\x01vorbis")
    assert int.from_bytes(ogg[identification + 12 : identification + 16], "little") == sounds[key]["playback_rate"]
    assert all(name.endswith(".ogg") for name in sound_names)
    assert manifest["format_version"] == pack_writer.FORMAT_VERSION
    assert manifest["sound_encoding"]["quality"] == 3


def test_palette_entries_hold_the_system_colors(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        palette_names = [name for name in archive.namelist() if name.startswith("palettes/")]
        assert len(palette_names) == EXPECTED_COUNTS["palettes"]
        for name in palette_names:
            data = archive.read(name)
            assert len(data) == 768
            assert data[0:3] == b"\xff\xff\xff" and data[765:768] == b"\x00\x00\x00"
            assert data[3:6] == bytes([0x80, 0, 0]) and data[246 * 3 : 246 * 3 + 3] == bytes([0xFF, 0xFB, 0xF0])


def test_sheet_documents_carry_sequences_and_atlas(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        names = [name for name in archive.namelist() if name.startswith("sheets/") and name.endswith(".json")]
        document = json.loads(archive.read(names[0]))
    assert document["transparent_index"] == 1
    assert document["cel_count"] == len(document["cels"])
    assert document["sequences"]
    assert {"width", "height", "atlas_x", "atlas_y"} <= set(document["cels"][0])


def test_manifest_and_movie(built_pack):
    with zipfile.ZipFile(built_pack["path"]) as archive:
        manifest = json.loads(archive.read("manifest.json"))
        movie_bytes = archive.read(extract.MOVIE_ENTRY)
        font_bytes = archive.read(fonts.PACK_ENTRY)
    assert manifest["game_id"] == "rrk"
    assert manifest["movie"]["width"] == 640 and manifest["movie"]["height"] == 480
    assert movie_bytes[:4] == b"OggS"
    assert font_bytes[:4] in fonts.TRUE_TYPE_SIGNATURES
    assert set(manifest["retail_hashes"]) == set(fingerprint.REQUIRED_FILES)


def test_catalog_has_key_lists_and_contact_sheets(built_pack):
    catalog_dir = built_pack["catalog"]
    with open(os.path.join(catalog_dir, "catalog.md"), encoding="utf-8") as handle:
        text = handle.read()
    assert "## Closing" in text and "ANI:Closing:" in text
    assert len(os.listdir(os.path.join(catalog_dir, "backgrounds"))) == EXPECTED_COUNTS["backgrounds"]
    assert os.listdir(os.path.join(catalog_dir, "sheets"))
