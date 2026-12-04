import pytest

from pipeline.tlc import sound

SOUND_CONTAINERS = ["RR1_SND", "MATCH", "TRAIN", "SORT", "LABEL", "POPUP"]


def test_all_clips_inspect(rr1_resources):
    clips = rr1_resources["SND"]
    assert len(clips) == 879
    assert {key.split(":")[0] for key in clips} == set(SOUND_CONTAINERS)
    combinations = {}
    for key, blob in clips.items():
        info = sound.inspect(blob)
        assert info["frame_count"] > 0
        assert info["duration_ms"] >= 0
        combination = (info["rate"], info["bits"], info["channels"])
        combinations[combination] = combinations.get(combination, 0) + 1
    print("SND format combinations:", combinations)
    assert combinations == {(22050, 8, 1): 876, (22254, 8, 1): 3}


def test_riff_bytes_are_untouched_prefix(rr1_resources):
    for blob in rr1_resources["SND"].values():
        riff = sound.riff_bytes(blob)
        assert blob[: len(riff)] == riff
        assert len(blob) - len(riff) < 512


def test_rejects_non_riff():
    with pytest.raises(sound.SoundFormatError):
        sound.inspect(b"WAVE" * 8)


def test_version_text(rr1_resources):
    text = sound.decode_text(rr1_resources["TEXT"]["FONT:50"])
    assert text
    assert "\x00" not in text
    assert all(character.isprintable() or character in "\r\n" for character in text)
