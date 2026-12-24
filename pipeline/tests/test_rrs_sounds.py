import collections
import struct

import pytest

from pipeline.games.rrs import fingerprint, resources, sounds
from pipeline.games.rrs.research import retail_layout, screen_files
from pipeline.tests.test_rrs_loader import rrs_loaded
from pipeline.tlc.pe_image import PeImage

RETAIL_ROLES = {sounds.SPEECH: 759, sounds.MUSIC: 36, sounds.PLACED_EFFECT: 51, sounds.CLIP: 194}
LIPS_WITHOUT_SOUND_IN_FILE = {"DUNSPCH:19530", "SAMSWSP:5011"}
RETAIL_UNEQUAL_LENGTHS = 17
ODD_RATE_CLIP = "DUNSPCH:2520"
MIRROR_FACT_MUSIC_TABLE_VA = 0x004827EC
MIRROR_FACT_MUSIC_COUNT = 12


def lips_blob(rows, version=2, drawn_for=15002, count=None, tail=b""):
    row_count = len(rows) if count is None else count
    body = struct.pack("<3h", version, drawn_for, row_count) + b"".join(struct.pack("<3h", *row) for row in rows) + tail
    return body.ljust(-(-len(body) // 512) * 512, b"\0")


def test_lips_fields():
    lips = sounds.parse_lips(lips_blob([(4, 0, 0), (0, 3, 12315), (7, 6, -5)]))
    assert lips == {"drawn_for": 15002, "mouths": [4, 0, 7], "mouth_milliseconds": 125}


def test_lips_longer_than_one_block():
    rows = [(index % 9, index, 0) for index in range(100)]
    blob = lips_blob(rows)
    assert len(blob) == 1024
    assert sounds.parse_lips(blob)["mouths"] == [row[0] for row in rows]


@pytest.mark.parametrize(
    "blob, message",
    [
        (b"", "0 bytes"),
        (lips_blob([(1, 0, 0)])[:-1], "511 bytes"),
        (lips_blob([(1, 0, 0)], version=0x200), "version 512"),
        (lips_blob([], count=0), "row count 0"),
        (lips_blob([(1, 0, 0)], count=-1), "row count -1"),
        (lips_blob([(1, 0, 0)], count=85), "past the end"),
        (lips_blob([(1, 0, 0)], tail=b"\1"), "after the last row"),
        (lips_blob([(-1, 0, 0)]), "negative mouth frame -1"),
    ],
)
def test_lips_rejects(blob, message):
    with pytest.raises(sounds.LipsFormatError, match=message):
        sounds.parse_lips(blob)


def test_mouth_events_stop_at_the_end_event():
    codes = [-4, 0, 1, 2, -2, -1]
    assert sounds.mouth_events([0, 1, 9], sounds.SAM_EVENT_OFFSET, codes) == [2, 3, 5]
    assert sounds.mouth_events([0, 1, 9], sounds.PLACED_TALKER_EVENT_OFFSET, codes) == [1, 2, 5]


def test_roles():
    compositions = [{"rows": [{"sounds": [{"sound": 700, "event": 1}]}, {"sounds": []}]}]
    music_key = min(sounds.MUSIC_KEYS)
    keys = ["ONE:5", music_key, "ONE:700", "ONE:9"]
    assert list(sounds.roles(keys, {"ONE:5"}, compositions).values()) == [
        sounds.SPEECH,
        sounds.MUSIC,
        sounds.PLACED_EFFECT,
        sounds.CLIP,
    ]


def test_retail_lips(rrs_loaded):
    waves = rrs_loaded["resources"]["WAVE"]
    lips = {key: resources.parse("LIPS", blob) for key, blob in rrs_loaded["resources"]["LIPS"].items()}
    assert len(lips) == 761
    assert lips.keys() - waves.keys() == LIPS_WITHOUT_SOUND_IN_FILE
    differences = []
    for key in lips.keys() & waves.keys():
        info = resources.parse("WAVE", waves[key])
        differences.append(len(lips[key]["mouths"]) - info["frame_count"] * 8 / info["rate"])
    assert sum(not -1 <= difference < 2 for difference in differences) == RETAIL_UNEQUAL_LENGTHS


def test_retail_roles(rrs_loaded):
    loaded = rrs_loaded["resources"]
    compositions = [resources.parse("COMB", blob) for blob in loaded["COMB"].values()]
    found = sounds.roles(loaded["WAVE"], loaded["LIPS"], compositions)
    assert collections.Counter(found.values()) == RETAIL_ROLES
    assert sounds.MUSIC_KEYS <= loaded["WAVE"].keys()
    assert not sounds.MUSIC_KEYS & loaded["LIPS"].keys()
    rates = {key: resources.parse("WAVE", blob)["rate"] for key, blob in loaded["WAVE"].items()}
    assert [key for key, rate in rates.items() if rate != 22050] == [ODD_RATE_CLIP]
    assert found[ODD_RATE_CLIP] == sounds.CLIP


def test_music_tables_name_music(rrs_loaded):
    image = PeImage(rrs_loaded["file_bytes"][fingerprint.EXECUTABLE])
    waves = {"WAVE": rrs_loaded["resources"]["WAVE"]}
    named = set()
    for unit_name in (screen_files.ACTIVITY, screen_files.SKILLWAY):
        for variant in screen_files.variants_for(image, unit_name):
            named.update(screen_files.find_key(waves, variant, "WAVE", number) for number in variant.music)
    table = image.read_bytes(MIRROR_FACT_MUSIC_TABLE_VA, 2 * MIRROR_FACT_MUSIC_COUNT)
    variant = screen_files.variants_for(image, "MirrorFact")[0]
    named.update(screen_files.find_key(waves, variant, "WAVE", number) for number in struct.unpack("<12h", table))
    assert None not in named
    assert named <= sounds.MUSIC_KEYS
    assert retail_layout.LIPS_ROW_MILLISECONDS == sounds.MOUTH_MILLISECONDS
