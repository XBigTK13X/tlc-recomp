import json
import os
import shutil
import zipfile

import pytest

from pipeline.games.rrf import animations, extract, fingerprint, pack_entries, pictures, resources, sheets, table_readers, unused_resources
from pipeline.tlc import pack_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")
SHADOWED_CD_IDS = [str(resource_id) for resource_id in range(3108, 3120)]
EXPECTED_COUNTS = {
    "backgrounds": 25,
    "palettes": 24,
    "sheets": 321,
    "characters": 50,
    "sounds": 2606,
    "tracks": 1572,
    "fonts": 7,
    "cursors": 10,
    "texts": 11,
    "passage_tables": 8,
    "movies": 34,
}


def synthetic_animation(frame_count, loop_index=None, loop=None):
    frames = tuple(
        animations.Frame((animations.Placement(index, 0, 0),), (), loop if index == loop_index else None)
        for index in range(frame_count)
    )
    return animations.Animation((), (), 1, frames)


def codes(events):
    return [event["code"] for event in events]


def test_frames_list_their_cels_back_to_front():
    frame = animations.Frame((animations.Placement(1, 2, 0), animations.Placement(3, 4, 1)), (0,), None)
    events = sheets.frame_events(frame)
    assert codes(events) == [sheets.SOUND_CUE, sheets.SET_COMPOSITE_COUNT, 1, 0]
    assert events[1]["x"] == 2
    assert codes(sheets.frame_events(animations.Frame((), (), None))) == [sheets.YIELD_TICK]


def test_counted_loop_sets_its_count_outside_the_body():
    events, starts = sheets.track(synthetic_animation(3, 2, animations.Loop(0, 0, 4)))
    assert codes(events) == [sheets.SET_REPEAT_COUNT, sheets.DEFINE_LABEL, 0, 0, sheets.REPEAT, 0, sheets.END]
    assert starts == [2, 3, 5]


def test_endless_loops_drop_the_unreached_frame():
    events, starts = sheets.track(synthetic_animation(2, 1, animations.Loop(0, 0, 0)))
    assert codes(events) == [0, sheets.LOOP]
    assert starts == [0, None]
    events, starts = sheets.track(synthetic_animation(4, 3, animations.Loop(1, 0, 0)))
    assert codes(events) == [0, sheets.DEFINE_LABEL, 0, 0, sheets.JUMP_TO_LABEL]
    assert starts == [0, 2, 3, None]


def table_strings(node):
    if isinstance(node, dict):
        return set().union(*(table_strings(value) for value in node.values()))
    if isinstance(node, list):
        return set().union(*(table_strings(value) for value in node))
    return {node} if isinstance(node, str) else set()


def test_unused_resources_are_left_out_of_every_group():
    unused_key = min(unused_resources.UNUSED_KEYS)
    unused_movie = min(unused_resources.UNUSED_MOVIES)
    built = {"clips": {unused_key: 1, "used": 2}, "tables": {unused_key: 3}}
    assert unused_resources.packed(built) == {"clips": {"used": 2}, "tables": {unused_key: 3}}
    assert unused_resources.packed_movies({unused_movie: 1, "used": 2}) == {"used": 2}
    assert unused_resources.UNUSED_MOVIES <= set(fingerprint.MOVIE_FILES)


def expected_entries(found):
    names = []
    for key in found["palette"]:
        names.append(f"palettes/{key}.pal")
    for key in found["picture"]:
        names.append(f"backgrounds/{key}.png")
    for key, payload in found["animation"].items():
        folder = "backgrounds" if sheets.is_backdrop(animations.decode_animation(payload)) else "sheets"
        names.append(f"{folder}/{key}.png")
    names += [f"sheets/{key}.json" for key in found["character"]]
    names += [f"sounds/{key}.ogg" for kind in ("sound", "speech") for key in found[kind]]
    names += [f"fonts/{key}.json" for key in found["font"]]
    names += [f"{key}.ogv" for key in found["movie"]]
    return names


@pytest.fixture(scope="module")
def built_pack():
    if not os.path.isdir(RRF_RETAIL_ROOT) or shutil.which("ffmpeg") is None:
        pytest.skip("RRF retail files or ffmpeg are not present")
    directory = os.path.join(REPO_ROOT, "work", "scratch", "rrf", "test_pack")
    pack_path = os.path.join(directory, "rrf.tlczip")
    try:
        counts = extract.extract(RRF_RETAIL_ROOT, pack_path, None)
    except fingerprint.RetailNotFoundError:
        pytest.skip("RRF retail files are incomplete")
    loaded = extract.load(RRF_RETAIL_ROOT)
    yield counts, pack_path, loaded
    shutil.rmtree(directory)


@pytest.mark.slow
def test_counts(built_pack):
    assert built_pack[0] == EXPECTED_COUNTS


@pytest.mark.slow
def test_sounds_are_vorbis(built_pack):
    with zipfile.ZipFile(built_pack[1]) as archive:
        manifest = json.loads(archive.read("manifest.json"))
        sound_names = [name for name in archive.namelist() if name.startswith("sounds/")]
        assert all(name.endswith(".ogg") and archive.read(name).startswith(b"OggS") for name in sound_names)
    assert manifest["format_version"] == pack_writer.FORMAT_VERSION
    assert manifest["sound_encoding"]["quality"] == 3


@pytest.mark.slow
def test_every_used_entry_and_movie_is_packed(built_pack):
    _, pack_path, loaded = built_pack
    found = resources.collect(loaded)
    shadowed = sorted(set(loaded["entries"]["HD"]) & set(loaded["entries"]["CD"]))
    assert [str(resource_id) for resource_id in shadowed] == SHADOWED_CD_IDS
    with zipfile.ZipFile(pack_path) as archive:
        names = set(archive.namelist())
        texts = json.loads(archive.read("data/texts.json"))
        passages = json.loads(archive.read("data/passages.json"))
        tracks = json.loads(archive.read("data/tracks.json"))
    unused = {table_readers.movie_file_key(name) for name in unused_resources.UNUSED_MOVIES} | unused_resources.UNUSED_KEYS
    used = {kind: {key: payload for key, payload in group.items() if key not in unused} for kind, group in found.items()}
    left_out = {kind: {key: payload for key, payload in group.items() if key in unused} for kind, group in found.items()}
    assert sum(len(group) for group in left_out.values()) == len(unused)
    assert [name for name in expected_entries(used) if name not in names] == []
    assert [name for name in expected_entries(left_out) if name in names] == []
    assert set(found["text"]) == set(texts)
    assert set(found["passage_table"]) == set(passages)
    assert set(used["track"]) <= set(tracks)
    assert unused.isdisjoint(tracks)
    assert len([name for name in names if name.startswith("cursors/EXE/")]) == 2 * EXPECTED_COUNTS["cursors"]


@pytest.mark.slow
def test_no_table_names_an_unused_resource(built_pack):
    with zipfile.ZipFile(built_pack[1]) as archive:
        tables = json.loads(archive.read("data/tables.json"))
    assert table_strings(tables).isdisjoint(unused_resources.UNUSED_KEYS)


@pytest.mark.slow
def test_backdrops_with_holes_are_also_sheets(built_pack):
    _, pack_path, loaded = built_pack
    found = resources.collect(loaded)
    with zipfile.ZipFile(pack_path) as archive:
        names = set(archive.namelist())
    for key, payload in found["animation"].items():
        animation = animations.decode_animation(payload)
        if sheets.is_backdrop(animation) and key not in unused_resources.UNUSED_KEYS:
            assert (f"sheets/{key}.json" in names) == sheets.has_holes(animation.cels[0])


@pytest.mark.slow
def test_every_sprite_has_a_known_palette_or_none(built_pack):
    _, pack_path, loaded = built_pack
    built = pack_entries.decode(resources.collect(loaded))
    chosen = pack_entries.screen_palettes(built)
    assert set(chosen.values()) - {None} <= set(built["palettes"])
    assert all(pictures.palette_id(int(key), []) is None for key in ("708", "5000"))
