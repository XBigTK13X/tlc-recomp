import collections
import os
import struct

import pytest

from pipeline.games.rr3 import graphics, sequences
from pipeline.tlc import ne_container

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_GAME_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d", "RR3WIN32")
CONTAINERS = ["RR30%d" % index for index in range(8)]

TAG = b"DAM\x1a"
END_OF_IMAGE = bytes((0, 1))
ROW_END = bytes((0, 0))


def words(*values):
    return b"".join(struct.pack("<H", value & 0xFFFF) for value in values)


def cel_bytes(width, height, body, packed=True, left=0, top=0, tail=b"\x47\x00"):
    header = bytearray(graphics.IMAGE_DATA_OFFSET)
    struct.pack_into("<Hhhhh", header, 4, width | 0x8000, left, top, left + width, top + height)
    struct.pack_into("<H", header, 0x10, 10 if packed else 0)
    return bytes(header) + body + tail


def solid_cel(width, height, value=5):
    body = b""
    for _ in range(height):
        body += bytes((width, value)) + ROW_END
    return cel_bytes(width, height, body + END_OF_IMAGE)


def script_ops(*ops):
    stream = b""
    for opcode, operands in ops:
        stream += words(opcode, *operands)
    return stream


def build(script_body, cels, pad=True):
    entries = []
    if script_body is not None:
        entries.append(("script", script_body))
    for cel in cels:
        entries.append(("cel", cel))
    count = len(entries)
    table_length = 2 * (count + 1)
    start = table_length + 4
    offsets = []
    position = start
    for kind, data in entries:
        offsets.append(position - 4)
        position += len(data)
    sentinel = position - 4
    table = words(*offsets, sentinel)
    assert len(table) == table_length
    blob = table + words(0x0301, 0x0047) + b"".join(data for _, data in entries)
    if pad:
        blob += bytes(-len(blob) % 512)
    return blob


def script_record(*ops, tail=words(0x0047)):
    stream = TAG + script_ops(*ops, (sequences.OP_SCRIPT_END, ()))
    return stream[:-2] + words(0x7FFF) + tail


def place(x_value, y_value, cel_index, flags=0):
    return (sequences.OP_PLACE_CEL, (x_value, y_value, cel_index, flags))


FRAME_END = (sequences.OP_FRAME_END, ())


def test_synthetic_script_with_cels_parses():
    script = script_record(place(10, 20, 0), place(-3, 4, 1, 1), FRAME_END, place(0, 0, 1), FRAME_END)
    blob = build(script, [solid_cel(3, 2), solid_cel(2, 2)])
    parsed = sequences.parse_sequence(blob)
    assert [record.kind for record in parsed.records] == ["script", "cel", "cel"]
    frames = parsed.script().frames()
    assert len(frames) == 2
    assert frames[0][1] == (sequences.OP_PLACE_CEL, (-3, 4, 1, 1))
    assert [(cel.width, cel.height) for cel in parsed.cels()] == [(3, 2), (2, 2)]
    assert parsed.cels()[0].indices == bytes((5,)) * 6


def test_cel_bank_has_no_script():
    blob = build(None, [solid_cel(2, 1), solid_cel(4, 3)])
    parsed = sequences.parse_sequence(blob)
    assert parsed.script() is None
    assert len(parsed.cels()) == 2


def test_flat_cel_uses_rect_and_ignores_size_fields():
    cel = cel_bytes(2, 2, bytes((1, 2, 3, 4)), packed=False)
    blob = build(None, [cel])
    parsed = sequences.parse_sequence(blob)
    assert parsed.cels()[0].indices == bytes((1, 2, 3, 4))
    assert not parsed.cels()[0].packed


def test_empty_cel_is_header_only():
    header = bytearray(graphics.IMAGE_DATA_OFFSET)
    struct.pack_into("<H", header, 4, 0x8000)
    blob = build(None, [bytes(header) + b"\x47\x00"])
    parsed = sequences.parse_sequence(blob)
    assert (parsed.cels()[0].width, parsed.cels()[0].height) == (0, 0)


def test_offsets_wrap_past_sixteen_bits():
    table_length = 6
    assert sequences.read_offsets(words(table_length, 0xFFF0, 0x0010) + bytes(0x20000))[1] == [6, 0xFFF0, 0x10010]


def test_every_operand_kind_round_trips():
    script = script_record(
        (sequences.OP_SOUND_START, (3, 1)),
        (sequences.OP_SOUND_STOP, (4,)),
        place(1, 2, 0),
        FRAME_END,
        (sequences.OP_REPEAT, (2, 0x8002)),
        FRAME_END,
    )
    blob = build(script, [solid_cel(1, 1)])
    parsed = sequences.parse_sequence(blob)
    opcodes = [opcode for opcode, _ in parsed.script().ops]
    assert opcodes == [
        sequences.OP_SOUND_START,
        sequences.OP_SOUND_STOP,
        sequences.OP_PLACE_CEL,
        sequences.OP_FRAME_END,
        sequences.OP_REPEAT,
        sequences.OP_FRAME_END,
        sequences.OP_SCRIPT_END,
    ]
    assert sequences.opcode_histogram(parsed)[sequences.OP_FRAME_END] == 2


def test_repeat_target_bias_prefers_the_loader_pointer():
    script = script_record(place(0, 0, 0), FRAME_END, place(0, 0, 0), FRAME_END, (sequences.OP_REPEAT, (7, 2)), FRAME_END)
    parsed = sequences.parse_sequence(build(script, [solid_cel(1, 1)]))
    assert parsed.script().repeat_bias == 2


def test_repeat_target_inside_an_operand_fails():
    script = script_record(place(0, 0, 0), FRAME_END, (sequences.OP_REPEAT, (4, 2)), FRAME_END)
    with pytest.raises(sequences.SequenceFormatError, match="repeat target"):
        sequences.parse_sequence(build(script, [solid_cel(1, 1)]))


def test_unknown_opcode_fails():
    script = TAG + words(0x7FF0, 0x7FFF) + words(0x0047)
    with pytest.raises(sequences.SequenceFormatError, match="unknown script op"):
        sequences.parse_sequence(build(script, []))


def test_unseen_hotspot_size_conflict_opcode_fails():
    script = TAG + words(0x7FF8, 1, 2, 3, 0x7FFF) + words(0x0047)
    with pytest.raises(sequences.SequenceFormatError, match="unknown script op"):
        sequences.parse_sequence(build(script, []))


def test_script_without_end_fails():
    script = TAG + words(sequences.OP_FRAME_END, sequences.OP_FRAME_END)
    with pytest.raises(sequences.SequenceFormatError, match="without an end op"):
        sequences.parse_sequence(build(script, []))


def test_truncated_operands_fail():
    script = TAG + words(sequences.OP_PLACE_CEL, 1, 2)
    with pytest.raises(sequences.SequenceFormatError, match="operands run past"):
        sequences.parse_sequence(build(script, []))


def test_unknown_script_tag_fails():
    with pytest.raises(sequences.SequenceFormatError, match="tag"):
        sequences.parse_bare_script(b"DOP\x1a" + words(0x7FFF))


def test_table_errors():
    with pytest.raises(sequences.SequenceFormatError, match="shorter"):
        sequences.read_offsets(b"\x06")
    with pytest.raises(sequences.SequenceFormatError, match="not valid"):
        sequences.read_offsets(words(7, 1, 2, 3))
    with pytest.raises(sequences.SequenceFormatError, match="not valid"):
        sequences.read_offsets(words(400, 1, 2))
    with pytest.raises(sequences.SequenceFormatError, match="repeats"):
        sequences.read_offsets(words(6, 6, 6) + bytes(16))


def test_end_offset_outside_blob_fails():
    blob = words(6, 8, 9000) + bytes(16)
    with pytest.raises(sequences.SequenceFormatError, match="outside the blob"):
        sequences.parse_sequence(blob)


def test_blob_continuing_a_page_past_the_end_offset_fails():
    blob = build(None, [solid_cel(1, 1)], pad=False) + bytes(600)
    with pytest.raises(sequences.SequenceFormatError, match="whole container page"):
        sequences.parse_sequence(blob)


def test_final_record_may_end_at_the_blob_end():
    blob = build(None, [solid_cel(1, 1)], pad=False)
    parsed = sequences.parse_sequence(blob[:-2])
    assert parsed.cels()[0].indices == bytes((5,))


@pytest.mark.parametrize(
    "mutation, message",
    [
        (lambda cel: cel[:4] + struct.pack("<H", 0x8003) + cel[6:], "row bytes"),
        (lambda cel: cel[:4] + struct.pack("<H", 2) + cel[6:], "0x8000"),
        (lambda cel: cel[:20], "header needs"),
        (lambda cel: cel[:0x32] + b"\x01", "cel pixels"),
    ],
)
def test_cel_failures(mutation, message):
    cel = solid_cel(2, 1)
    with pytest.raises(sequences.SequenceFormatError, match=message):
        sequences.parse_sequence(build(None, [mutation(cel)]))


def test_cel_with_negative_rect_fails():
    cel = bytearray(solid_cel(2, 1))
    struct.pack_into("<hhhh", cel, 6, 5, 0, 2, 1)
    with pytest.raises(sequences.SequenceFormatError, match="empty"):
        sequences.parse_sequence(build(None, [bytes(cel)]))


def test_bare_script_parses_and_requires_zero_padding():
    blob = TAG + script_ops(place(0, 121, 0), FRAME_END, (sequences.OP_SCRIPT_END, ())) + bytes(40)
    parsed = sequences.parse_bare_script(blob)
    assert len(parsed.frames()) == 1
    assert sequences.is_bare_script(blob)
    with pytest.raises(sequences.SequenceFormatError, match="not zero"):
        sequences.parse_bare_script(blob + b"\x01")


def test_frames_split_on_frame_end_and_keep_a_final_open_frame():
    script = sequences.Script(TAG, [(sequences.OP_PLACE_CEL, (0, 0, 0, 0)), (sequences.OP_SCRIPT_END, ())], 0, 2)
    assert len(script.frames()) == 1


def retail_sequences():
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    found = {}
    for name in CONTAINERS:
        parsed = ne_container.read(os.path.join(RR3_GAME_ROOT, name + ".DLL"))
        for resource_id, blob in sorted(parsed["types"]["GGGG"].items()):
            if not graphics.is_still(blob):
                found[(name, resource_id)] = blob
    return found


def test_retail_every_sequence_parses_and_every_cel_decodes():
    found = retail_sequences()
    assert len(found) == 173
    bare = {key for key, blob in found.items() if sequences.is_bare_script(blob)}
    assert len(bare) == 2
    kinds = collections.Counter()
    histogram = collections.Counter()
    cel_count = 0
    script_count = 0
    biases = collections.Counter()
    place_flags = collections.Counter()
    for key, blob in found.items():
        if key in bare:
            sequences.parse_bare_script(blob)
            continue
        parsed = sequences.parse_sequence(blob)
        script = parsed.script()
        cels = parsed.cels()
        if script is None:
            kinds["cel bank"] += 1
        elif cels:
            kinds["script and cels"] += 1
        else:
            kinds["script only"] += 1
        histogram.update(sequences.opcode_histogram(parsed))
        for record in parsed.records:
            if record.kind == "cel":
                cel_count += 1
                assert record.payload.slack in (0, 2, 4)
                assert len(record.payload.indices) == record.payload.width * record.payload.height
            else:
                script_count += 1
                biases[record.payload.repeat_bias] += 1
                for opcode, operands in record.payload.ops:
                    if opcode == sequences.OP_PLACE_CEL:
                        place_flags[operands[3]] += 1
    assert kinds == {"script and cels": 141, "cel bank": 29, "script only": 1}
    assert cel_count == 4227
    assert script_count == 181
    assert biases == {2: 180, 1: 1}
    assert dict(histogram) == {
        sequences.OP_PLACE_CEL: 14852,
        sequences.OP_FRAME_END: 6510,
        sequences.OP_SOUND_START: 644,
        sequences.OP_REPEAT: 236,
        sequences.OP_SOUND_STOP: 75,
        sequences.OP_SCRIPT_END: 181,
    }
    assert set(place_flags) <= {0, 1, 4, 5, 6}


def test_retail_unused_opcodes_never_occur():
    found = retail_sequences()
    for key, blob in found.items():
        if sequences.is_bare_script(blob):
            continue
        histogram = sequences.opcode_histogram(sequences.parse_sequence(blob))
        assert sequences.OP_HOTSPOT not in histogram
