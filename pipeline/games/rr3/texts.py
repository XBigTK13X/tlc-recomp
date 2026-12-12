import struct

SECTOR = 512
RECORD_MARKER = b"\x01\x03"
RECORD_TABLE_LIMIT = 64
RECORD_TAGS = (b"G\0", b"T\0")
ESCAPE = 0xFF
CARRIAGE_RETURN = 0x0D
LINE_FEED = 0x0A
TAB = 0x09
GLYPH_CODES = (0x17, 0x18)
CODE_UNDERLINE = 2
CODE_COLOR = 3
CODE_TAB_STOPS = 4
CODE_CENTER = 5
CODE_ANNOTATION = 6
SENTENCE_PARTS = "TDRNWYSO"
SUSPECT_PREFIXES = ("S=", "s=")
SUSPECT_COUNT = 4


class TextFormatError(ValueError):
    pass


def parse_annotation(argument):
    label = argument.decode("latin-1")
    if label.startswith(SUSPECT_PREFIXES):
        fields = label[2:].split(",")
        if len(fields) != SUSPECT_COUNT or not all(field.isascii() and field.isdigit() for field in fields):
            raise TextFormatError("suspect annotation is not four comma separated numbers")
        return ("suspects", tuple(int(field) for field in fields))
    if not label or any(letter.upper() not in SENTENCE_PARTS for letter in label):
        raise TextFormatError("sentence part annotation has an unknown letter")
    return ("sentence_order", label)


def parse_escape(data, position):
    if position + 2 >= len(data):
        raise TextFormatError("control sequence is cut off")
    code = data[position + 1]
    argument_start = position + 2
    if code == CODE_COLOR:
        color = data[argument_start]
        end = argument_start + 1
        if color in (0, ESCAPE) or data[end : end + 1] != bytes([ESCAPE]):
            raise TextFormatError("color control needs exactly one color byte")
        return ("color", color), end + 1
    end = data.find(ESCAPE, argument_start)
    if end < 0:
        raise TextFormatError("control sequence has no closing byte")
    argument = data[argument_start:end]
    if code in (CODE_UNDERLINE, CODE_CENTER):
        if argument:
            raise TextFormatError(f"control code {code} takes no argument")
        name = "underline_toggle" if code == CODE_UNDERLINE else "center_toggle"
        return (name,), end + 1
    if code == CODE_ANNOTATION:
        return parse_annotation(argument), end + 1
    if code == CODE_TAB_STOPS:
        raise TextFormatError("tab stop control (code 4) is used by no retail blob and is not supported")
    raise TextFormatError(f"unknown control code {code}")


def tokenize(text):
    data = text.encode("latin-1")
    tokens = []
    run = bytearray()
    position = 0

    def flush():
        if run:
            tokens.append(("text", run.decode("latin-1")))
            run.clear()

    while position < len(data):
        byte = data[position]
        if byte == ESCAPE:
            flush()
            token, position = parse_escape(data, position)
            tokens.append(token)
            continue
        if byte in (CARRIAGE_RETURN, LINE_FEED):
            flush()
            if byte == CARRIAGE_RETURN or data[position - 1 : position] != b"\r":
                tokens.append(("line_break",))
        elif byte == TAB:
            flush()
            tokens.append(("tab",))
        elif byte == ord("%"):
            if data[position + 1 : position + 2] != b"s":
                raise TextFormatError("percent sign that is not a %s field")
            flush()
            tokens.append(("field",))
            position += 1
        elif 0x20 <= byte < 0x7F or byte in GLYPH_CODES:
            run.append(byte)
        else:
            raise TextFormatError(f"byte {byte:#04x} is neither a glyph nor a control")
        position += 1
    flush()
    return tokens


def require_padding(blob, payload_end, label):
    if len(blob) % SECTOR:
        raise TextFormatError(f"{label} is not a multiple of {SECTOR} bytes")
    if any(blob[payload_end:]):
        raise TextFormatError(f"{label} has non-zero bytes after its payload")
    if len(blob) - payload_end >= SECTOR:
        raise TextFormatError(f"{label} padding spans a whole sector")


def read_string(blob, start, label):
    end = blob.find(0, start)
    if end < 0:
        raise TextFormatError(f"{label} string has no terminator")
    text = blob[start:end].decode("latin-1")
    tokenize(text)
    return text, end + 1


def read_offsets(blob, table_bytes, label):
    if table_bytes % 2 or table_bytes > len(blob):
        raise TextFormatError(f"{label} offset table size {table_bytes} is not valid")
    return struct.unpack_from(f"<{table_bytes // 2}H", blob, 0)


def is_record_table(blob):
    if len(blob) < 2:
        return False
    table_bytes = struct.unpack_from("<H", blob, 0)[0]
    return 4 <= table_bytes < RECORD_TABLE_LIMIT and blob[table_bytes : table_bytes + 2] == RECORD_MARKER


def parse_records(blob):
    table_bytes = struct.unpack_from("<H", blob, 0)[0]
    offsets = read_offsets(blob, table_bytes, "TTTT")
    position = table_bytes + len(RECORD_MARKER)
    records = []
    for ii, offset in enumerate(offsets[:-1]):
        if offset + len(RECORD_MARKER) != position:
            raise TextFormatError(f"TTTT record {ii} offset does not follow the previous record")
        tag = blob[position : position + 2]
        if tag not in RECORD_TAGS:
            raise TextFormatError(f"TTTT record {ii} has an unknown tag")
        text, position = read_string(blob, position + 2, f"TTTT record {ii}")
        records.append({"tag": tag[:1].decode("latin-1"), "text": text})
    if offsets[-1] != position:
        raise TextFormatError("TTTT end offset does not match the end of the records")
    require_padding(blob, position, "TTTT")
    return {"shape": "records", "records": records}


def parse_prose(blob):
    text, end = read_string(blob, 0, "TTTT prose")
    if not text:
        raise TextFormatError("TTTT prose is empty")
    require_padding(blob, end, "TTTT")
    return {"shape": "prose", "text": text}


def parse_text(blob):
    if is_record_table(blob):
        return parse_records(blob)
    return parse_prose(blob)


def parse_phrases(blob):
    if len(blob) < 2:
        raise TextFormatError("FFFF blob is shorter than its first offset")
    table_bytes = struct.unpack_from("<H", blob, 0)[0]
    if table_bytes == 0:
        if len(blob) != SECTOR or any(blob):
            raise TextFormatError("empty FFFF list is not one zero sector")
        return []
    offsets = read_offsets(blob, table_bytes, "FFFF")
    position = table_bytes
    phrases = []
    for ii, offset in enumerate(offsets):
        if offset != position:
            raise TextFormatError(f"FFFF phrase {ii} offset does not follow the previous phrase")
        text, position = read_string(blob, position, f"FFFF phrase {ii}")
        if not text:
            raise TextFormatError(f"FFFF phrase {ii} is empty")
        phrases.append(text)
    require_padding(blob, position, "FFFF")
    return phrases
