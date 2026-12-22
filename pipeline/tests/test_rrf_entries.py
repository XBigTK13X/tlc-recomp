import collections
import os
import struct

import pytest

from pipeline.games.rrf import compression, entries, extract
from pipeline.games.rrf.compression import CompressionError
from pipeline.games.rrf.entries import EntryError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")

LITERAL_LENGTHS = [8] * 226 + [9] * 60
POSITION_LENGTHS = [7] * 128
SHARED_IDS = range(3108, 3120)
FIXED_PALETTE_ID = 5002
KINDS_HD = {
    "animation": 229,
    "character": 43,
    "font": 6,
    "palette": 21,
    "passage_table": 8,
    "sound": 1,
    "text": 11,
    "track": 181,
}
KINDS_CD = {
    "animation": 139,
    "character": 13,
    "font": 2,
    "palette": 7,
    "picture": 2,
    "sound": 1165,
    "speech": 1595,
    "track": 3,
}
SAMPLE = b"reader " * 60 + bytes(range(256)) * 3 + b"z" * 300 + bytes(5000) + b"reader rabbit"


def codes_of(lengths):
    codes = {}
    code = 0
    previous = 0
    for length, symbol in sorted((length, symbol) for symbol, length in enumerate(lengths) if length):
        code <<= length - previous
        codes[symbol] = f"{code:0{length}b}"
        code += 1
        previous = length
    return codes


def find_match(data, position):
    best = (0, 0)
    for distance in (1, 7, 256):
        length = 0
        while (
            distance <= position
            and length < 287
            and position + length < len(data)
            and data[position + length] == data[position + length - distance]
        ):
            length += 1
        best = max(best, (length, distance))
    return best


def token_bits(data, literals, positions):
    bits = []
    position = 0
    while position < len(data):
        length, distance = find_match(data, position)
        if length < 3:
            bits.append(literals[data[position]])
            position += 1
            continue
        symbol = min(length + 253, 285)
        bits.append(literals[symbol])
        if symbol == 285:
            bits.append(f"{length - 32:08b}")
        bits.append(positions[distance - 1 >> 6] + f"{distance - 1 & 63:06b}")
        position += length
    return "".join(bits)


def packed_stream(size, bits):
    bits += "0" * (-len(bits) % 8)
    return struct.pack("<IH", size, 0) + int(bits, 2).to_bytes(len(bits) // 8, "big")


def pack_block(data, own_positions):
    tables = "0" + "".join(f"1{length - 1:04b}" for length in LITERAL_LENGTHS)
    position_lengths = compression.default_position_lengths()
    if own_positions:
        position_lengths = POSITION_LENGTHS
        tables += "1" + "".join(f"{length:04b}" for length in position_lengths)
    else:
        tables += "0"
    return packed_stream(len(data), tables + token_bits(data, codes_of(LITERAL_LENGTHS), codes_of(position_lengths)))


def file_bytes(blocks, total=None):
    size = sum(unpacked for unpacked, _packed in blocks) if total is None else total
    body = b"".join(struct.pack("<II", unpacked, len(packed)) + packed for unpacked, packed in blocks)
    return struct.pack("<4sI", b"COMP", size) + body


def packed_file(data, own_positions=False):
    return file_bytes([(len(data), pack_block(data, own_positions))])


def entry_of(payload, kind="XXXX", flag=0, declared_size=None):
    size = len(payload) if declared_size is None else declared_size
    return {"flag": flag, "kind": kind, "declared_size": size, "payload": payload}


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    loaded = extract.load(RRF_RETAIL_ROOT)["entries"]
    return {name: entries.decode_container(loaded[name], name) for name in loaded}


@pytest.mark.parametrize("own_positions", [False, True])
def test_packed_entry_round_trip(own_positions):
    payload = packed_file(SAMPLE, own_positions)
    assert len(payload) < len(SAMPLE)
    entry = entry_of(payload, flag=1, declared_size=len(SAMPLE))
    assert entries.unpack(entry, "synthetic") == SAMPLE


def test_plain_and_packed_blocks_join():
    payload = file_bytes([(5, b"plain"), (len(SAMPLE), pack_block(SAMPLE, False)), (3, b"end")])
    assert compression.unpack(payload) == b"plain" + SAMPLE + b"end"


def test_single_symbol_tables():
    literal_table = "0" + "10000" * 3 + f"{65:09b}"
    position_table = "1" + "0001" * 3 + f"{0:07b}"
    assert compression.unpack_block(packed_stream(40, literal_table + position_table), 40) == b"A" * 40


def test_surplus_packed_bytes_are_ignored():
    block = pack_block(SAMPLE, False) + b"surplus"
    assert compression.unpack(file_bytes([(len(SAMPLE), block), (3, b"end")])) == SAMPLE + b"end"


def test_default_position_lengths():
    counts = collections.Counter(compression.default_position_lengths())
    assert counts == {2: 1, 4: 2, 5: 3, 6: 7, 7: 18, 8: 47, 9: 50}


@pytest.mark.parametrize(
    "payload, message",
    [
        (b"COMP", "no COMP header"),
        (packed_file(SAMPLE)[:-40], "are left"),
        (file_bytes([(5, b"plain")], total=9), "ends after 5 of 9"),
        (file_bytes([(5, b"plain")], total=4), "hold 5 bytes, expected 4"),
        (file_bytes([(5, b"plain")]) + b"x", "1 bytes follow"),
        (file_bytes([(0, b""), (5, b"plain")]), "empty block"),
        (file_bytes([(9, b"abc")]), "cannot hold a packed block"),
        (file_bytes([(900, pack_block(SAMPLE, False))]), "its header says 900"),
        (file_bytes([(len(SAMPLE), pack_block(SAMPLE, False)[:-40])]), "packed data ends after"),
        (file_bytes([(400, packed_stream(400, "0" * 1600))]), "complete prefix code"),
        (file_bytes([(400, packed_stream(400, "0" * 40))]), "run past the end"),
        (file_bytes([(40, packed_stream(40, "0" + "10000" * 3 + f"{256:09b}" + "0" * 40))]), "before the start"),
        (file_bytes([(40, packed_stream(40, "0" + "10000" * 3 + f"{300:09b}" + "0" * 40))]), "single symbol 300"),
    ],
)
def test_corrupt_streams_fail(payload, message):
    with pytest.raises(CompressionError, match=message):
        compression.unpack(payload)
    with pytest.raises(EntryError):
        entries.unpack(entry_of(payload, flag=1, declared_size=len(SAMPLE)), "synthetic")


def test_declared_size_is_checked():
    with pytest.raises(EntryError, match="synthetic: unpacks to 6"):
        entries.unpack(entry_of(file_bytes([(6, b"sample")]), flag=1, declared_size=7), "synthetic")


def test_flag_1_without_magic_is_copied():
    assert entries.unpack(entry_of(b"ANG\0data", "ANG", flag=1), "synthetic") == b"ANG\0data"


@pytest.mark.parametrize(
    "tag, payload, kind",
    [
        ("ANG", b"ANG\0data", entries.ANIMATION),
        ("CHR", b"CHR\0data", entries.CHARACTER),
        ("FNT0", b"FNT0data", entries.FONT),
        ("KWAV", b"KWAVdata", entries.SOUND),
        ("P800", b"P800data", entries.PICTURE),
        ("SNCM", b"SNCMdata", entries.TRACK),
        ("SNC", b"SNC\0data", entries.TRACK),
        ("XXXX", struct.pack("<III", 12, 16, 0) + b"KWAVSNCM", entries.SPEECH),
        ("XXXX", struct.pack("<II", 8, 0) + b"KWAVdata", entries.SPEECH),
        ("XXXX", struct.pack("<II", 8, 0) + b"KWAV" + bytes(756), entries.SPEECH),
        ("XXXX", bytes(768), entries.PALETTE),
        ("XXXX", bytes(28032), entries.PASSAGE_TABLE),
        ("Some", b"Some" + bytes(28028), entries.PASSAGE_TABLE),
        ("Some", b"Some text\r\n", entries.TEXT),
        ("XXXX", b"Other\ttext\r\n", entries.TEXT),
    ],
)
def test_kind_dispatch(tag, payload, kind):
    assert entries.decode(entry_of(payload, tag), "synthetic") == {"kind": kind, "payload": payload}


@pytest.mark.parametrize(
    "tag, payload, message",
    [
        ("ANG", b"CHR\0data", "tagged ANG"),
        ("NEWK", b"NEWK\0\1\2", "unknown kind NEWK"),
        ("XXXX", b"\0\1\2\3\4", "unknown kind XXXX"),
        ("XXXX", struct.pack("<III", 12, 16, 0) + b"KWAVnone", "unknown kind XXXX"),
        ("XXXX", b"", "unknown kind XXXX"),
    ],
)
def test_unknown_kinds_fail(tag, payload, message):
    with pytest.raises(EntryError, match=message):
        entries.decode(entry_of(payload, tag), "synthetic")


def test_palette_reserves_black_and_white():
    colors = entries.read_palette(bytes([9, 8, 7]) + bytes([200, 100, 50]) * 254 + bytes([1, 2, 3]))
    assert colors == [(0, 0, 0)] + [(200, 100, 50)] * 254 + [(255, 255, 255)]
    with pytest.raises(EntryError, match="767 bytes"):
        entries.read_palette(bytes(767))


def test_retail_kinds(retail):
    counts = {name: collections.Counter(entry["kind"] for entry in decoded.values()) for name, decoded in retail.items()}
    assert counts == {"HD": KINDS_HD, "CD": KINDS_CD}


def test_retail_shared_ids_match(retail):
    assert all(retail["HD"][resource_id] == retail["CD"][resource_id] for resource_id in SHARED_IDS)


def test_retail_palettes(retail):
    palettes = {
        resource_id: entries.read_palette(entry["payload"])
        for decoded in retail.values()
        for resource_id, entry in decoded.items()
        if entry["kind"] == entries.PALETTE
    }
    assert len(palettes) == 28
    assert all(len(colors) == 256 and max(map(max, colors[1:255])) > 63 for colors in palettes.values())
    assert {resource_id for resource_id, colors in palettes.items() if colors[1] != (255, 0, 255)} == {FIXED_PALETTE_ID}
