import collections
import os
import struct

import pytest

from pipeline.games.rr3 import resource_directory, sounds
from pipeline.tlc import ne_container, sound

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_GAME_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d", "RR3WIN32")


def chunk(chunk_id, payload, pad=b"\0"):
    return chunk_id + struct.pack("<I", len(payload)) + payload + pad * (len(payload) & 1)


def format_chunk(rate=22050, bits=8, channels=1, tag=1):
    block_align = channels * bits // 8
    return chunk(b"fmt ", struct.pack("<HHIIHH", tag, channels, rate, rate * block_align, block_align, bits))


def info_chunk(name):
    value = name + b"\0"
    payload = b"INAM" + struct.pack("<I", len(value)) + value + b"\xc4" * (len(value) & 1)
    return chunk(b"INFO", payload)


def wave_blob(chunks, size_adjust=0, padding=20):
    body = b"WAVE" + b"".join(chunks)
    return b"RIFF" + struct.pack("<I", len(body) + size_adjust) + body + bytes(padding)


@pytest.mark.parametrize("name", [None, b"CLIP1", b"CLIP"])
@pytest.mark.parametrize("pcm,size_adjust", [(b"\x80\x81", 0), (b"\x80\x81\x82", 0), (b"\x80\x81\x82", -1)])
def test_wavx(name, pcm, size_adjust):
    chunks = [format_chunk()]
    if name is not None:
        chunks.append(info_chunk(name))
    chunks.append(chunk(b"data", pcm))
    parsed = sounds.parse_wavx(wave_blob(chunks, size_adjust))
    assert parsed["pcm"] == pcm
    assert parsed["name"] == (None if name is None else name.decode())
    written = sounds.to_wav(parsed)
    info = sound.inspect(written)
    assert (info["rate"], info["bits"], info["channels"], info["frame_count"]) == (22050, 8, 1, len(pcm))
    assert info["chunks"] == ["fmt ", "data"]
    assert sound.riff_bytes(written) == written
    assert sounds.parse_wavx(written)["pcm"] == pcm


def test_wavx_16_bit():
    parsed = sounds.parse_wavx(wave_blob([format_chunk(bits=16), chunk(b"data", b"\1\0\2\0")]))
    assert parsed["bits"] == 16
    assert sound.inspect(sounds.to_wav(parsed))["frame_count"] == 2


@pytest.mark.parametrize(
    "blob",
    [
        wave_blob([format_chunk(), chunk(b"fact", b"\0\0"), chunk(b"data", b"\0\0")]),
        wave_blob([format_chunk(), chunk(b"data", b"\0\0"), chunk(b"junk", b"")]),
        wave_blob([chunk(b"data", b"\0\0"), format_chunk()]),
        wave_blob([format_chunk(rate=44100), chunk(b"data", b"\0\0")]),
        wave_blob([format_chunk(channels=2), chunk(b"data", b"\0\0")]),
        wave_blob([format_chunk(tag=2), chunk(b"data", b"\0\0")]),
        wave_blob([format_chunk(bits=16), chunk(b"data", b"\0\0\0")]),
        wave_blob([format_chunk(), chunk(b"INFO", chunk(b"ICMT", b"x\0")), chunk(b"data", b"\0\0")]),
        wave_blob([format_chunk(), chunk(b"data", b"\0\0")])[:-20] + b"\1",
        wave_blob([format_chunk()]),
        b"RIFX" + bytes(40),
    ],
)
def test_bad_wavx_fails(blob):
    with pytest.raises(sounds.SoundFormatError):
        sounds.parse_wavx(blob)


def bank_blob(sound_ids, padding=b"\0\0"):
    return struct.pack(f"<H{len(sound_ids)}H", len(sound_ids), *sound_ids) + padding


def test_bank():
    directory = {("WAVX", 5): ["X.DLL"], ("WAVX", 6): ["X.DLL"]}
    assert sounds.parse_bank(bank_blob([5, 6]), directory) == [5, 6]


@pytest.mark.parametrize(
    "blob",
    [bank_blob([5, 7]), bank_blob([5], b"\1\0"), bank_blob([]), struct.pack("<HH", 4, 5), b"\1"],
)
def test_bad_bank_fails(blob):
    with pytest.raises(sounds.SoundFormatError):
        sounds.parse_bank(blob, {("WAVX", 5): ["X.DLL"]})


def midi_file(tracks, midi_format=0, division=96, tail=b""):
    header = b"MThd" + struct.pack(">IHHH", 6, midi_format, len(tracks), division)
    return header + b"".join(b"MTrk" + struct.pack(">I", len(track)) + track for track in tracks) + tail


END = b"\x00\xff\x2f\x00"
NOTES = b"\x00\x90\x3c\x40" + b"\x60\x3c\x00" + b"\x00\xc0\x05" + END
TEMPO = b"\x60\xff\x51\x03\x0f\x42\x40" + END


def test_midi():
    parsed = sounds.parse_midi(midi_file([NOTES]))
    assert parsed == {"format": 0, "track_count": 1, "division": 96, "length_ticks": 96, "length_seconds": 0.5}


def test_midi_tempo_map():
    long_track = b"\x81\x40\x90\x3c\x40" + END
    parsed = sounds.parse_midi(midi_file([TEMPO, long_track], midi_format=1, tail=b"\x2f\x00"))
    assert parsed["length_ticks"] == 192
    assert parsed["length_seconds"] == pytest.approx(1.5)


@pytest.mark.parametrize(
    "data",
    [
        midi_file([NOTES], midi_format=2),
        midi_file([NOTES, NOTES]),
        midi_file([NOTES], division=0x8000),
        midi_file([NOTES[:-4]]),
        midi_file([b"\x00\x3c\x40" + END]),
        midi_file([NOTES + b"\x00"]),
        midi_file([NOTES], tail=b"\x01"),
        midi_file([NOTES])[:-2],
        b"MTrk" + bytes(20),
    ],
)
def test_bad_midi_fails(data):
    with pytest.raises(sounds.SoundFormatError):
        sounds.parse_midi(data)


def retail_containers():
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    containers = {}
    for file_name in sorted(os.listdir(RR3_GAME_ROOT)):
        if file_name.upper().endswith(".DLL"):
            containers[file_name.upper()] = ne_container.read(os.path.join(RR3_GAME_ROOT, file_name))["types"]
    return containers


def test_retail_clips():
    formats = collections.Counter()
    names = collections.Counter()
    clip_count = 0
    for types in retail_containers().values():
        for blob in types.get("WAVX", {}).values():
            parsed = sounds.parse_wavx(blob)
            assert len(blob) % 512 == 0
            written = sounds.to_wav(parsed)
            assert sound.inspect(written)["frame_count"] == len(parsed["pcm"]) // (parsed["bits"] // 8)
            formats[(parsed["rate"], parsed["bits"])] += 1
            names[parsed["name"] is None] += 1
            clip_count += 1
    assert clip_count == 2629
    assert formats == {(22050, 8): 2408, (11025, 8): 213, (22050, 16): 8}
    assert names == {False: 2607, True: 22}


def test_retail_banks():
    containers = retail_containers()
    with open(os.path.join(RR3_GAME_ROOT, "RR3WIN.EXE"), "rb") as handle:
        directory = resource_directory.to_mapping(resource_directory.read(handle.read()))
    bank_count = 0
    for types in containers.values():
        for resource_id, blob in types.get("SNDB", {}).items():
            sound_ids = sounds.parse_bank(blob, directory)
            assert sound_ids == list(range(resource_id, resource_id + len(sound_ids)))
            bank_count += 1
    assert bank_count == 38


def test_retail_midi():
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    file_names = sorted(name for name in os.listdir(RR3_GAME_ROOT) if name.upper().endswith(".MID"))
    assert len(file_names) == 8
    for file_name in file_names:
        with open(os.path.join(RR3_GAME_ROOT, file_name), "rb") as handle:
            parsed = sounds.parse_midi(handle.read())
        assert (parsed["format"], parsed["track_count"], parsed["division"]) == (0, 1, 480)
        assert parsed["length_seconds"] > 0
        print(file_name, parsed["length_ticks"], round(parsed["length_seconds"], 1))
