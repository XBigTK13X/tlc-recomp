import os

import pytest

from pipeline.tlc import ne_container

EXPECTED_INVENTORY = {
    "RR1_256.DLL": {"PMAP": (5, 500, 900), "RRGB": (5, 500, 900), "ASEQ": (87, 500, 7089)},
    "RR1_SND.DLL": {"SND": (551, 300, 8523), "NFNT": (3, 500, 502)},
    "FONT.DAT": {"NFNT": (1, 50, 50), "TEXT": (1, 50, 50)},
    "MATCH256.DLL": {"PMAP": (1, 2000, 2000), "RRGB": (1, 2000, 2000), "ASEQ": (10, 2000, 2042)},
    "MATCH.DLL": {"SND": (55, 2000, 2603)},
    "TRAIN256.DLL": {"PMAP": (1, 3000, 3000), "RRGB": (1, 3000, 3000), "ASEQ": (48, 3001, 3230)},
    "TRAIN.DLL": {"SND": (88, 3000, 3310)},
    "SORT256.DLL": {"PMAP": (1, 4000, 4000), "RRGB": (1, 4000, 4000), "ASEQ": (24, 4010, 4252)},
    "SORT.DLL": {"SND": (74, 4000, 4603)},
    "LABEL256.DLL": {"PMAP": (1, 5000, 5000), "RRGB": (1, 5000, 5000), "ASEQ": (39, 5000, 5038)},
    "LABEL.DLL": {"SND": (63, 5000, 5064)},
    "POPUP256.DLL": {"ASEQ": (65, 22000, 22159)},
    "POPUP.DLL": {"SND": (48, 22000, 22047)},
}


@pytest.mark.parametrize("file_name", sorted(EXPECTED_INVENTORY))
def test_container_inventory(rr1_containers, file_name):
    container = rr1_containers[file_name]
    summary = {
        type_name: (len(entries), min(entries), max(entries))
        for type_name, entries in container["types"].items()
    }
    assert summary == EXPECTED_INVENTORY[file_name]
    assert container["unnamed"] == {}


def test_rejects_non_ne_bytes():
    with pytest.raises(ne_container.NeFormatError):
        ne_container.parse(b"not an executable" * 8)


def test_rejects_pe_executable(rr1_game_dir):
    with pytest.raises(ne_container.NeFormatError):
        ne_container.read(os.path.join(rr1_game_dir, "RR32.EXE"))
