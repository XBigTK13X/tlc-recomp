import collections
import struct

import pytest

from pipeline.games.rrs import compositions, fingerprint, resources
from pipeline.games.rrs.compositions import CompositionFormatError
from pipeline.games.rrs.research import retail_layout, screen_files
from pipeline.tests.test_rrs_loader import rrs_loaded
from pipeline.tlc.pe_image import PeImage

RECORD_SIZE = 512
RETAIL_ROW_KINDS = {"sequence": 789, "region": 1263, "sequence_region": 29, "end": 1}
RETAIL_WITHOUT_BACKDROP = 3
RETAIL_OWN_POSITION_COUNT = 17
RETAIL_SOUND_ROW_COUNT = 60
RETAIL_SOUND_COUNT = 84
RETAIL_NEGATIVE_LOOKUP_COUNT = 15
SHARED_ART_ROOMS = {"SW10": "SW22", "SW11": "SW23", "SW12": "SW24"}
STARTUP = "Startup"


def composition_blob(rows, backdrop=7, version=1, tail=b"", size=RECORD_SIZE):
    offset = 6 + 12 * len(rows)
    packed_rows = b""
    blocks = b""
    for *fields, sounds in rows:
        packed_rows += struct.pack("<6h", *fields, offset + len(blocks) if sounds else 0)
        if sounds:
            blocks += struct.pack("<h", len(sounds)) + b"".join(struct.pack("<2h", *entry) for entry in sounds)
    blob = struct.pack("<3h", version, backdrop, len(rows)) + packed_rows + blocks + tail
    return blob.ljust(size, b"\0")


PLACED = (1001, 5, -6, 50, 60, [])


def test_header():
    composition = compositions.parse(composition_blob([PLACED]))
    assert (composition["backdrop"], composition["palette"]) == (7, 7)
    bare = compositions.parse(composition_blob([PLACED], backdrop=0))
    assert (bare["backdrop"], bare["palette"]) == (None, None)


def test_sequence_rows_keep_their_order_and_position():
    rows = [PLACED, (1002, 0, 0, 20, 30, []), (1003, 0, 9, 20, 30, [])]
    parsed = compositions.parse(composition_blob(rows))["rows"]
    assert [row["number"] for row in parsed] == [1001, 1002, 1003]
    assert [row["position"] for row in parsed] == [[5, -6], None, [0, 9]]
    assert parsed[0] == {
        "kind": compositions.SEQUENCE,
        "number": 1001,
        "lookup_number": 1001,
        "position": [5, -6],
        "rectangle": [5, -6, 50, 60],
        "sounds": [],
    }


@pytest.mark.parametrize(
    "number, right, kind, lookup_number",
    [
        (-3, -30, compositions.REGION, 3),
        (-1001, -30, compositions.REGION, 1001),
        (-1999, -30, compositions.REGION, 1999),
        (-2000, -30, compositions.SEQUENCE_REGION, 2000),
        (-2201, -30, compositions.SEQUENCE_REGION, 2201),
        (-2201, 30, compositions.SEQUENCE_REGION, -2201),
        (0, 30, compositions.END, 0),
    ],
)
def test_region_rows(number, right, kind, lookup_number):
    row = compositions.parse(composition_blob([(number, 10, 20, right, 40, [])]))["rows"][0]
    assert (row["kind"], row["number"], row["lookup_number"]) == (kind, abs(number), lookup_number)
    assert row["rectangle"] == [10, 20, 30, 40]
    assert row["position"] is None


def test_row_sounds():
    rows = [(1001, 5, 6, 50, 60, [(9, 4), (8, 11)]), (-3, 0, 0, -5, 5, []), (1002, 1, 1, 2, 2, [(7, 0)])]
    parsed = compositions.parse(composition_blob(rows))["rows"]
    assert parsed[0]["sounds"] == [{"sound": 9, "event": 4}, {"sound": 8, "event": 11}]
    assert parsed[1]["sounds"] == []
    assert parsed[2]["sounds"] == [{"sound": 7, "event": 0}]


def test_find_row_takes_the_first_match():
    rows = [PLACED, (-1, 0, 0, -5, 5, []), (-1, 9, 9, -15, 15, []), (-4010, 0, 0, 5, 5, [])]
    composition = compositions.parse(composition_blob(rows))
    assert compositions.find_row(composition, 1001) == 0
    assert compositions.find_row(composition, 1) == 1
    assert compositions.find_row(composition, 4010) is None
    assert compositions.find_row(composition, -4010) == 3


def test_references():
    rows = [(1001, 5, 6, 50, 60, [(9, 4), (9, 5)]), PLACED, (-2201, 0, 0, -5, 5, []), (-3, 0, 0, -5, 5, [])]
    composition = compositions.parse(composition_blob(rows))
    assert compositions.references(composition) == {"ASEQ": [7, 1001, 2201], "RRGB": [7], "WAVE": [9]}
    bare = compositions.parse(composition_blob([PLACED], backdrop=0))
    assert compositions.references(bare) == {"ASEQ": [1001], "RRGB": [], "WAVE": []}


@pytest.mark.parametrize(
    "blob, message",
    [
        (b"\1\0\7", "header runs past"),
        (composition_blob([PLACED], size=0)[:-1], "row 0 runs past"),
        (composition_blob([(1001, 5, 6, 50, 60, [(9, 4)])], size=0)[:-1], "sounds of row 0 runs past"),
        (composition_blob([PLACED], version=2), "version 2"),
        (composition_blob([PLACED], backdrop=-7), "negative backdrop"),
        (composition_blob([]), "0 rows"),
        (composition_blob([(999, 5, 6, 50, 60, [])]), "unknown number 999"),
        (composition_blob([(1001, 5, 6, -50, 60, [])]), "negative right edge"),
        (composition_blob([(-3, 50, 6, -5, 60, [])]), "inverted rectangle"),
        (composition_blob([(0, 5, 6, 50, 60, []), PLACED]), "before its last row"),
        (composition_blob([(1001, 5, 6, 50, 60, [(0, 4)])]), "invalid sound"),
        (composition_blob([PLACED], tail=b"\0\1"), "after the last row block"),
        (struct.pack("<9h", 1, 7, 1, 1001, 5, 6, 50, 60, 20) + bytes(20), "instead of 18"),
        (struct.pack("<9h", 1, 7, 1, 1001, 5, 6, 50, 60, 18) + bytes(20), "lists 0 sounds"),
    ],
)
def test_rejects(blob, message):
    with pytest.raises(CompositionFormatError, match=message):
        compositions.parse(blob)


@pytest.fixture(scope="module")
def retail_compositions(rrs_loaded):
    return {key: resources.parse("COMB", blob) for key, blob in rrs_loaded["resources"]["COMB"].items()}


def test_retail_compositions(rrs_loaded, retail_compositions):
    assert len(retail_compositions) == 309
    assert {len(blob) for blob in rrs_loaded["resources"]["COMB"].values()} == {RECORD_SIZE}
    rows = [row for composition in retail_compositions.values() for row in composition["rows"]]
    assert collections.Counter(row["kind"] for row in rows) == RETAIL_ROW_KINDS
    sequence_rows = [row for row in rows if row["kind"] == compositions.SEQUENCE]
    assert sum(row["position"] is None for row in sequence_rows) == RETAIL_OWN_POSITION_COUNT
    assert sum(bool(row["sounds"]) for row in rows) == RETAIL_SOUND_ROW_COUNT
    assert sum(len(row["sounds"]) for row in rows) == RETAIL_SOUND_COUNT
    assert sum(row["lookup_number"] < 0 for row in rows) == RETAIL_NEGATIVE_LOOKUP_COUNT
    without_backdrop = [key for key, composition in retail_compositions.items() if composition["backdrop"] is None]
    assert len(without_backdrop) == RETAIL_WITHOUT_BACKDROP
    assert {key.split(":")[0] for key in without_backdrop} == {"BEZEL"}


def test_retail_sequence_regions_belong_to_a_placed_sequence(retail_compositions):
    for key, composition in retail_compositions.items():
        placed = {row["number"] for row in composition["rows"] if row["kind"] == compositions.SEQUENCE}
        regions = {row["number"] for row in composition["rows"] if row["kind"] == compositions.SEQUENCE_REGION}
        assert regions <= placed, key


def test_retail_references_resolve_in_the_files_of_every_screen(rrs_loaded, retail_compositions):
    loaded_types = rrs_loaded["resources"]
    image = PeImage(rrs_loaded["file_bytes"][fingerprint.EXECUTABLE])
    checked = set()
    for unit_name in [*dict.fromkeys(retail_layout.STATE_CLASSES.values()), STARTUP]:
        for variant in screen_files.variants_for(image, unit_name):
            for key, composition in retail_compositions.items():
                file_name = key.split(":")[0]
                if file_name not in variant.files:
                    continue
                checked.add(key)
                _check_references(loaded_types, variant, key, composition)
    assert checked == set(retail_compositions)


def _check_references(loaded_types, variant, key, composition):
    file_name = key.split(":")[0]
    for type_name, numbers in compositions.references(composition).items():
        for number in numbers:
            assert screen_files.find_key(loaded_types, variant, type_name, number), (key, type_name, number)
    if composition["backdrop"] is not None:
        for type_name in ("ASEQ", "RRGB"):
            expected = f"{file_name}:{composition['backdrop']}"
            assert screen_files.find_key(loaded_types, variant, type_name, composition["backdrop"]) == expected


def test_retail_rooms_with_shared_art_repeat_the_same_records(rrs_loaded):
    records = rrs_loaded["resources"]["COMB"]
    for first_room, second_room in SHARED_ART_ROOMS.items():
        first, second = (
            [records[key] for key in sorted(records) if key.startswith(f"{room}:")] for room in (first_room, second_room)
        )
        assert first and first == second
