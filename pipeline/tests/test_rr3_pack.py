import hashlib
import json
import os
import shutil
import struct
import zipfile

import pytest

from pipeline import build_config
from pipeline.games.rr3 import extract, music, sequences, sheets
from pipeline.tlc import pack_writer

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d")
BUILD_JSON = os.path.join(REPO_ROOT, build_config.BUILD_CONFIG_NAME)

EXPECTED_COUNTS = {
    "palettes": 43,
    "backgrounds": 27,
    "sheets": 225,
    "sounds": 2629,
    "music": 8,
    "fonts": 2,
    "texts": 283,
    "phrases": 24,
    "sound_banks": 38,
    "tables": 1,
    "sound_formats": {"11025Hz_8bit_1ch": 213, "22050Hz_16bit_1ch": 8, "22050Hz_8bit_1ch": 2408},
}


def sha256_of(path):
    with open(path, "rb") as file_handle:
        return hashlib.sha256(file_handle.read()).hexdigest()


def script(ops):
    return sequences.Script(b"DAM ", ops, 0, sequences.REPEAT_BIAS_LOADER_POINTER)


def place(cel_index, flags=0, x_value=0):
    return (sequences.OP_PLACE_CEL, (x_value, 0, cel_index, flags))


FRAME_END = (sequences.OP_FRAME_END, ())
SCRIPT_END = (sequences.OP_SCRIPT_END, ())


def two_pixel_cel():
    return sheets.cel_document(2, 1, b"\x02\x03", b"\xff\x00", True)


def codes(track):
    return [item["code"] for item in track]


def test_frames_become_cel_groups_and_empty_frames_yield():
    ops = [(sequences.OP_SOUND_START, (7, 1)), place(0), place(0), FRAME_END, FRAME_END, place(0), SCRIPT_END]
    track = sheets.convert_script(script(ops), sheets.CelTable([two_pixel_cel()], []))
    assert codes(track) == [-500, -3, 0, 0, -12, -3, 0, -1]
    assert (track[0]["x"], track[0]["y"], track[1]["x"]) == (7, 1, 2)


@pytest.mark.parametrize(
    "slot_bit, set_count, define_label, repeat",
    [(0, -19, -7, -20), (sequences.REPEAT_SLOT_FLAG, -23, -22, -24)],
)
def test_counted_repeat_uses_the_slot(slot_bit, set_count, define_label, repeat):
    target = sequences.REPEAT_BIAS_LOADER_POINTER
    ops = [place(0), FRAME_END, (sequences.OP_REPEAT, (target, slot_bit | 3)), SCRIPT_END]
    track = sheets.convert_script(script(ops), sheets.CelTable([two_pixel_cel()], []))
    assert codes(track) == [set_count, define_label, -3, 0, repeat, -1]
    assert track[0]["x"] == 3


def test_endless_repeat_loops_or_jumps():
    frame = [place(0), FRAME_END]
    from_start = frame + [(sequences.OP_REPEAT, (sequences.REPEAT_BIAS_LOADER_POINTER, 0)), SCRIPT_END]
    track = sheets.convert_script(script(from_start), sheets.CelTable([two_pixel_cel()], []))
    assert codes(track) == [-3, 0, -2, -1]
    second_frame = 1 + sequences.OPERAND_COUNTS[sequences.OP_PLACE_CEL] + 1
    from_second = frame + frame + [(sequences.OP_REPEAT, (second_frame + sequences.REPEAT_BIAS_LOADER_POINTER, 0)), SCRIPT_END]
    track = sheets.convert_script(script(from_second), sheets.CelTable([two_pixel_cel()], []))
    assert codes(track) == [-3, 0, -7, -3, 0, -5, -1]


def test_mirrored_cels_are_appended_once_above_foreign_indices():
    ops = [place(0, 1), place(0, 1), place(3), place(2, 1), FRAME_END, SCRIPT_END]
    cel_table = sheets.CelTable([two_pixel_cel()], [script(ops)])
    track = sheets.convert_script(script(ops), cel_table)
    assert codes(track) == [-3, 4, 4, 3, 2, -1]
    cels = cel_table.padded()
    assert len(cels) == 5
    assert (cels[4]["indices"], cels[4]["alpha"]) == (b"\x03\x02", b"\x00\xff")


def test_key_index_and_uncovered_pixels_are_transparent():
    assert sheets.keyed_alpha(bytes([0, 1, 2]), b"\xff\xff\xff") == b"\xff\x00\xff"
    assert sheets.keyed_alpha(bytes([0, 2]), b"\x00\xff") == b"\x00\xff"


def test_stereo_mixes_to_mono_and_silence_fails():
    assert music.mix_to_mono(b"\x02\x00\x04\x00") == b"\x03\x00"
    with pytest.raises(music.MusicRenderError, match="silent"):
        music.mix_to_mono(bytes(8))


def test_missing_synth_is_named(monkeypatch):
    monkeypatch.setattr(music.shutil, "which", lambda name: None)
    with pytest.raises(music.MusicRenderError, match="fluidsynth"):
        music.require_synth("")


def test_missing_soundfont_is_named(monkeypatch, tmp_path):
    monkeypatch.setattr(music.shutil, "which", lambda name: name)
    with pytest.raises(music.MusicRenderError, match="soundfont_path"):
        music.require_synth("")
    absent = os.path.join(str(tmp_path), "absent.sf2")
    with pytest.raises(music.MusicRenderError, match="absent.sf2"):
        music.require_synth(absent)


@pytest.fixture(scope="module")
def rr3_built_packs(tmp_path_factory):
    if not os.path.isdir(RR3_RETAIL_ROOT):
        pytest.skip("RR3 retail files not present")
    soundfont_path = extract.configured_soundfont(BUILD_JSON) if os.path.isfile(BUILD_JSON) else ""
    if shutil.which(music.SYNTH_BINARY) is None or not os.path.isfile(soundfont_path):
        pytest.skip("fluidsynth or the build.json soundfont is not present")
    directory = str(tmp_path_factory.mktemp("rr3_pack"))
    paths = [os.path.join(directory, name) for name in ("first.tlczip", "second.tlczip")]
    counts = [extract.extract(RR3_RETAIL_ROOT, path, None, soundfont_path) for path in paths]
    return {"paths": paths, "counts": counts[0]}


def test_counts(rr3_built_packs):
    assert rr3_built_packs["counts"] == EXPECTED_COUNTS


def test_two_builds_are_identical(rr3_built_packs):
    first, second = rr3_built_packs["paths"]
    assert sha256_of(first) == sha256_of(second)


def test_pack_contents(rr3_built_packs):
    with zipfile.ZipFile(rr3_built_packs["paths"][0]) as archive:
        manifest = json.loads(archive.read("manifest.json"))
        sound_entries = {name: archive.read(name) for name in archive.namelist() if name.startswith("sounds/")}
    music_entries = [name for name in sound_entries if name.startswith("sounds/MUSIC/")]
    header = sound_entries[music_entries[0]]
    music_format = struct.unpack_from("<BI", header, header.index(b"\x01vorbis") + 11)
    assert manifest["game_id"] == "rr3"
    assert manifest["format_version"] == pack_writer.FORMAT_VERSION
    assert manifest["sound_encoding"]["codec"] == "vorbis"
    assert manifest["sound_encoding"]["quality"] == 3
    assert all(name.endswith(".ogg") and data.startswith(b"OggS") for name, data in sound_entries.items())
    assert manifest["retail_version_text"].startswith("Copyright © ")
    assert len(music_entries) == 8
    assert music_format == (1, 22050)


def test_donor_cels_follow_the_sheets_own_cels(monkeypatch):
    donor_cel = sequences.Cel(2, 1, 0, 0, True, b"\x02\x03", b"\x01\x00", 2, 0)
    records = {
        b"own": [sequences.Record(0, 0, 0, "script", None, script([place(0, 1), FRAME_END, SCRIPT_END]))],
        b"donor": [sequences.Record(0, 0, 0, "cel", None, donor_cel)],
    }
    monkeypatch.setattr(sequences, "is_bare_script", lambda blob: False)
    monkeypatch.setattr(sequences, "parse_sequence", lambda blob: sequences.Sequence(0, [], records[blob]))
    assert sheets.from_sequence_blob(b"own")["meta"] == [0]
    joined = sheets.from_sequence_blob(b"own", b"donor")
    assert joined["meta"] == [1]
    assert joined["cel_count"] == 2


def fake_sequence(monkeypatch, *ops):
    cels = [sequences.Cel(2, 1, 0, 0, True, b"\x02\x03", b"\x01\x00", 2, 0) for _ in range(2)]
    records = [sequences.Record(0, 0, 0, "script", None, script([*ops, SCRIPT_END]))]
    records += [sequences.Record(0, 0, 0, "cel", None, cel) for cel in cels]
    monkeypatch.setattr(sequences, "is_bare_script", lambda blob: False)
    monkeypatch.setattr(sequences, "parse_sequence", lambda blob: sequences.Sequence(0, [], records))


def test_delta_movies_count_cels_from_one_and_keep_them(monkeypatch):
    fake_sequence(monkeypatch, place(1), FRAME_END, place(2), FRAME_END)
    sheet = sheets.from_sequence_blob(b"movie", is_delta_movie=True)
    assert [(item["code"], item["flags"]) for item in sheet["tracks"][0] if item["code"] >= 0] == [(0, 4), (1, 4)]


def test_a_sheet_that_names_foreign_cels_needs_a_donor(monkeypatch):
    fake_sequence(monkeypatch, place(0), place(2), FRAME_END)
    with pytest.raises(sheets.ConversionError, match="has no donor"):
        sheets.require_paired_cels("sheet", sheets.from_sequence_blob(b"sheet"))
