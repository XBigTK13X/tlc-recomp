import struct

from pipeline.games.rr3 import graphics

OP_REPEAT = 0x7FFA
OP_SOUND_STOP = 0x7FFB
OP_SOUND_START = 0x7FFC
OP_PLACE_CEL = 0x7FFD
OP_FRAME_END = 0x7FFE
OP_SCRIPT_END = 0x7FFF
OP_HOTSPOT = 0x7FF9

OPERAND_COUNTS = {
    OP_HOTSPOT: 4,
    OP_REPEAT: 2,
    OP_SOUND_STOP: 1,
    OP_SOUND_START: 2,
    OP_PLACE_CEL: 4,
    OP_FRAME_END: 0,
    OP_SCRIPT_END: 0,
}
OP_NAMES = {
    OP_HOTSPOT: "hotspot",
    OP_REPEAT: "repeat",
    OP_SOUND_STOP: "sound_stop",
    OP_SOUND_START: "sound_start",
    OP_PLACE_CEL: "place_cel",
    OP_FRAME_END: "frame_end",
    OP_SCRIPT_END: "script_end",
}

SCRIPT_TAGS = (b"DAM\x1a", b"DAM ")
RECORD_PREFIX_SIZE = 4
TAG_SIZE = 4
SHARED_END_WORD = 2
FIRST_OP_OFFSET = RECORD_PREFIX_SIZE + TAG_SIZE
WRAP = 0x10000
REPEAT_SLOT_FLAG = 0x8000
REPEAT_COUNT_MASK = 0x7FFF
REPEAT_BIAS_LOADER_POINTER = 2
REPEAT_BIAS_TABLE_POINTER = 1
PLACE_FLAG_MIRROR = 1
CONTAINER_PAD = 512
CEL_ROW_BYTES_OFFSET = 4
CEL_RECT_OFFSET = 6
CEL_PACKING_OFFSET = 0x10
CEL_MIN_SIZE = graphics.IMAGE_HEADER_SIZE


class SequenceFormatError(ValueError):
    pass


class Cel:
    def __init__(self, width, height, source_left, source_top, packed, indices, covered, size, slack):
        self.width = width
        self.height = height
        self.source_left = source_left
        self.source_top = source_top
        self.packed = packed
        self.indices = indices
        self.covered = covered
        self.size = size
        self.slack = slack


class Script:
    def __init__(self, tag, ops, end_offset, repeat_bias):
        self.tag = tag
        self.ops = ops
        self.end_offset = end_offset
        self.repeat_bias = repeat_bias

    def frames(self):
        frames = []
        current = []
        for op in self.ops:
            if op[0] == OP_FRAME_END:
                frames.append(current)
                current = []
            elif op[0] != OP_SCRIPT_END:
                current.append(op)
        if current:
            frames.append(current)
        return frames


class Record:
    def __init__(self, index, offset, end, kind, lead, payload):
        self.index = index
        self.offset = offset
        self.end = end
        self.kind = kind
        self.lead = lead
        self.payload = payload


class Sequence:
    def __init__(self, table_length, offsets, records):
        self.table_length = table_length
        self.offsets = offsets
        self.records = records

    def script(self):
        if self.records and self.records[0].kind == "script":
            return self.records[0].payload
        return None

    def cels(self):
        first = 1 if self.script() is not None else 0
        return [record.payload for record in self.records[first:] if record.kind == "cel"]

    def is_script_bank(self):
        return any(record.kind == "script" for record in self.records[1:])


def parse_cel(blob):
    if len(blob) < CEL_MIN_SIZE:
        raise SequenceFormatError(f"cel has {len(blob)} bytes, header needs {CEL_MIN_SIZE}")
    row_field, left, top, right, bottom = struct.unpack_from("<Hhhhh", blob, CEL_ROW_BYTES_OFFSET)
    if not row_field & graphics.ROW_BYTES_PIXMAP_FLAG:
        raise SequenceFormatError("cel row bytes field lacks the 0x8000 flag")
    width = right - left
    height = bottom - top
    if width == 0 and height == 0 and row_field == graphics.ROW_BYTES_PIXMAP_FLAG:
        return Cel(0, 0, left, top, False, b"", b"", CEL_MIN_SIZE, len(blob) - CEL_MIN_SIZE)
    if width <= 0 or height <= 0:
        raise SequenceFormatError(f"cel rect {width}x{height} is empty")
    if row_field & graphics.ROW_BYTES_MASK != width:
        raise SequenceFormatError(f"cel row bytes {row_field & graphics.ROW_BYTES_MASK} differ from width {width}")
    packing = struct.unpack_from("<H", blob, CEL_PACKING_OFFSET)[0]
    try:
        if packing:
            indices, covered, _, end = graphics.decode_packed(blob, width, height)
        else:
            indices, covered, _, end = graphics.decode_flat(blob, width, height)
    except graphics.GraphicsFormatError as error:
        raise SequenceFormatError(f"cel pixels: {error}") from error
    return Cel(width, height, left, top, bool(packing), indices, covered, end, len(blob) - end)


def parse_ops(blob, start, limit):
    ops = []
    cursor = start
    while True:
        if cursor + 2 > limit:
            raise SequenceFormatError("script runs past its record without an end op")
        opcode = struct.unpack_from("<H", blob, cursor)[0]
        if opcode not in OPERAND_COUNTS:
            raise SequenceFormatError(f"unknown script op {opcode:#06x} at {cursor}")
        count = OPERAND_COUNTS[opcode]
        if cursor + 2 + count * 2 > limit:
            raise SequenceFormatError(f"op {opcode:#06x} operands run past the record")
        if opcode in (OP_PLACE_CEL, OP_HOTSPOT):
            operands = struct.unpack_from("<hhHH", blob, cursor + 2)
        else:
            operands = struct.unpack_from(f"<{count}H", blob, cursor + 2)
        ops.append((opcode, operands))
        cursor += 2 + count * 2
        if opcode == OP_SCRIPT_END:
            return ops, cursor - 2


def repeat_targets_valid(ops, bias):
    boundaries = set()
    word = 0
    for opcode, _ in ops:
        boundaries.add(word)
        word += 1 + OPERAND_COUNTS[opcode]
    return all(operands[0] - bias in boundaries for opcode, operands in ops if opcode == OP_REPEAT)


def choose_repeat_bias(ops, biases):
    for bias in biases:
        if repeat_targets_valid(ops, bias):
            return bias
    raise SequenceFormatError("repeat target is not an op boundary under any known base")


def parse_script(blob, offset, limit, biases):
    tag = bytes(blob[offset + RECORD_PREFIX_SIZE:offset + FIRST_OP_OFFSET])
    if tag not in SCRIPT_TAGS:
        raise SequenceFormatError(f"script tag {tag!r} is not a known tag")
    ops, end_offset = parse_ops(blob, offset + FIRST_OP_OFFSET, limit)
    return Script(tag, ops, end_offset, choose_repeat_bias(ops, biases))


def parse_bare_script(blob):
    if bytes(blob[:TAG_SIZE]) not in SCRIPT_TAGS:
        raise SequenceFormatError("bare script lacks a script tag")
    ops, end_offset = parse_ops(blob, TAG_SIZE, len(blob))
    if any(blob[end_offset + 2:]):
        raise SequenceFormatError("bytes after the bare script end are not zero")
    return Script(bytes(blob[:TAG_SIZE]), ops, end_offset, choose_repeat_bias(ops, (REPEAT_BIAS_LOADER_POINTER,)))


def read_offsets(blob):
    if len(blob) < 4:
        raise SequenceFormatError("sequence shorter than its table")
    table_length = struct.unpack_from("<H", blob, 0)[0]
    if table_length % 2 or table_length < 4 or table_length > len(blob):
        raise SequenceFormatError(f"offset table length {table_length} is not valid")
    words = struct.unpack_from(f"<{table_length // 2}H", blob, 0)
    offsets = []
    previous = 0
    for word in words:
        value = word
        if previous:
            while value < previous:
                value += WRAP
        if previous and value == previous:
            raise SequenceFormatError("offset table repeats an offset")
        offsets.append(value)
        previous = value
    return table_length, offsets


def parse_sequence(blob):
    table_length, offsets = read_offsets(blob)
    sentinel = offsets[-1]
    if sentinel > len(blob):
        raise SequenceFormatError("end offset lies outside the blob")
    if len(blob) - (sentinel + RECORD_PREFIX_SIZE) >= CONTAINER_PAD:
        raise SequenceFormatError("blob continues past its end offset by a whole container page")
    records = []
    for index in range(len(offsets) - 1):
        offset = offsets[index]
        end = offsets[index + 1]
        limit = min(end + RECORD_PREFIX_SIZE, len(blob))
        lead = struct.unpack_from("<HH", blob, offset)
        start = offset + RECORD_PREFIX_SIZE
        if bytes(blob[start:start + 3]) == b"DAM":
            biases = (REPEAT_BIAS_LOADER_POINTER,) if index == 0 else (REPEAT_BIAS_LOADER_POINTER, REPEAT_BIAS_TABLE_POINTER)
            script = parse_script(blob, offset, limit, biases)
            records.append(Record(index, offset, end, "script", lead, script))
        else:
            cel = parse_cel(bytes(blob[start:limit]))
            records.append(Record(index, offset, end, "cel", lead, cel))
    return Sequence(table_length, offsets, records)


def is_bare_script(blob):
    return bytes(blob[:TAG_SIZE]) in SCRIPT_TAGS


def opcode_histogram(sequence):
    histogram = {}
    for record in sequence.records:
        if record.kind != "script":
            continue
        for opcode, _ in record.payload.ops:
            histogram[opcode] = histogram.get(opcode, 0) + 1
    return histogram
