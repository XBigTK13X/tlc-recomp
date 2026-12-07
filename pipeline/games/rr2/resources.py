import struct

WORD_RECORD_SIZE = 12
WORD_FIELD_SIZE = 10
FRAGMENT_RECORD_SIZE = 6
LETTER_WORD_RECORD_SIZE = 8
LETTER_GROUP_COUNT = 26
GROUP_END_SOUND_ID = -1
GROUP_END_WORD = "XXX"
LIPS_RECORD_VALUES = 24
LIPS_RECORD_SIZE = LIPS_RECORD_VALUES * 2
LIPS_END_VALUE = -1
LIPS_MAX_VALUE = 100
STRN_MAX_COUNT = 127


class ResourceFormatError(ValueError):
    pass


def require_zero_tail(blob, offset, label):
    if any(blob[offset:]):
        raise ResourceFormatError(f"{label}: nonzero bytes after the payload at offset {offset}")


def decode_c_string(field, label):
    end = field.find(b"\x00")
    if end < 0:
        raise ResourceFormatError(f"{label}: string field of {len(field)} bytes has no NUL terminator")
    if any(field[end:]):
        raise ResourceFormatError(f"{label}: bytes after the NUL terminator")
    return field[:end]


def require_lowercase(raw, label):
    if not raw:
        raise ResourceFormatError(f"{label}: empty word")
    if not all(97 <= byte <= 122 for byte in raw):
        raise ResourceFormatError(f"{label}: word bytes are not lowercase ASCII")
    return raw.decode("ascii")


def fixed_records(blob, record_size, label):
    records = []
    offset = 0
    while offset < len(blob):
        record = blob[offset:offset + record_size]
        if not any(record):
            break
        if len(record) < record_size:
            raise ResourceFormatError(f"{label}: truncated record at offset {offset}")
        records.append(record)
        offset += record_size
    require_zero_tail(blob, offset, label)
    return records


def parse_wmgw(blob):
    label = "WMGW"
    if not blob:
        raise ResourceFormatError(f"{label}: empty blob")
    records = []
    for index, record in enumerate(fixed_records(blob, WORD_RECORD_SIZE, label)):
        record_label = f"{label} record {index}"
        sound_id = struct.unpack_from("<h", record, 0)[0]
        raw = decode_c_string(record[2:], record_label)
        if sound_id == GROUP_END_SOUND_ID and raw == GROUP_END_WORD.encode("ascii"):
            records.append((sound_id, GROUP_END_WORD))
            continue
        if sound_id <= 0:
            raise ResourceFormatError(f"{record_label}: sound id {sound_id} is not positive")
        records.append((sound_id, require_lowercase(raw, record_label)))
    if not records:
        raise ResourceFormatError(f"{label}: no records")
    return records


def split_groups(records):
    groups = []
    current = []
    for sound_id, word in records:
        if sound_id == GROUP_END_SOUND_ID:
            groups.append(current)
            current = []
        else:
            current.append((sound_id, word))
    if current:
        groups.append(current)
    return groups


def parse_wmbw(blob):
    label = "WMBW"
    fragments = []
    for index, record in enumerate(fixed_records(blob, FRAGMENT_RECORD_SIZE, label)):
        record_label = f"{label} record {index}"
        fragments.append(require_lowercase(decode_c_string(record, record_label), record_label))
    if not fragments:
        raise ResourceFormatError(f"{label}: no records")
    return fragments


def parse_wmlf(blob):
    label = "WMLF"
    groups = []
    current = []
    offset = 0
    while len(groups) < LETTER_GROUP_COUNT:
        record = blob[offset:offset + LETTER_WORD_RECORD_SIZE]
        record_label = f"{label} record {offset // LETTER_WORD_RECORD_SIZE}"
        if len(record) < LETTER_WORD_RECORD_SIZE:
            raise ResourceFormatError(f"{label}: blob ends after {len(groups)} of {LETTER_GROUP_COUNT} letter groups")
        raw = decode_c_string(record, record_label)
        offset += LETTER_WORD_RECORD_SIZE
        if raw == GROUP_END_WORD.encode("ascii"):
            groups.append(current)
            current = []
        else:
            current.append(require_lowercase(raw, record_label))
    require_zero_tail(blob, offset, label)
    return groups


def pascal_strings(blob, offset, count, label):
    strings = []
    for index in range(count):
        if offset >= len(blob):
            raise ResourceFormatError(f"{label}: count {count} runs past the blob at string {index}")
        length = blob[offset]
        end = offset + 1 + length
        if end > len(blob):
            raise ResourceFormatError(f"{label}: string {index} of length {length} runs past the blob")
        strings.append(blob[offset + 1:end])
        offset = end
    require_zero_tail(blob, offset, label)
    return strings


def parse_strn(blob):
    label = "STRN"
    if not blob:
        raise ResourceFormatError(f"{label}: empty blob")
    count = blob[0]
    if count == 0 or count > STRN_MAX_COUNT:
        raise ResourceFormatError(f"{label}: count {count} outside 1..{STRN_MAX_COUNT}")
    raw_strings = pascal_strings(blob, 1, count, label)
    return [require_lowercase(raw, f"{label} string {index}") for index, raw in enumerate(raw_strings)]


def is_sstr_byte(byte):
    return 97 <= byte <= 122 or 65 <= byte <= 90 or 48 <= byte <= 57


def parse_sstr(blob):
    label = "SSTR"
    if len(blob) < 2:
        raise ResourceFormatError(f"{label}: blob shorter than the count field")
    count = struct.unpack_from("<h", blob, 0)[0]
    if count <= 0:
        raise ResourceFormatError(f"{label}: count {count} is not positive")
    strings = []
    for index, raw in enumerate(pascal_strings(blob, 2, count, label)):
        if not all(is_sstr_byte(byte) for byte in raw):
            raise ResourceFormatError(f"{label} string {index}: bytes outside ASCII letters and digits")
        strings.append(raw.decode("ascii"))
    return strings


def lips_values(record, byte_order):
    prefix = "<" if byte_order == "little" else ">"
    values = list(struct.unpack(prefix + "%dh" % LIPS_RECORD_VALUES, record))
    if LIPS_END_VALUE not in values:
        return None
    end = values.index(LIPS_END_VALUE)
    if any(values[end + 1:]):
        return None
    if not all(0 <= value <= LIPS_MAX_VALUE for value in values[:end]):
        return None
    return values[:end]


def parse_lips(blob):
    label = "LIPS"
    records = []
    for index, record in enumerate(fixed_records(blob, LIPS_RECORD_SIZE, label)):
        for byte_order in ("little", "big"):
            values = lips_values(record, byte_order)
            if values is not None:
                records.append({"byte_order": byte_order, "values": values})
                break
        else:
            raise ResourceFormatError(f"{label} record {index}: no byte order gives values 0..{LIPS_MAX_VALUE} ended by {LIPS_END_VALUE}")
    if not records:
        raise ResourceFormatError(f"{label}: no records")
    return records


PARSERS = {
    "WMGW": parse_wmgw,
    "WMBW": parse_wmbw,
    "WMLF": parse_wmlf,
    "STRN": parse_strn,
    "SSTR": parse_sstr,
    "LIPS": parse_lips,
}


def parse(type_name, blob):
    if type_name not in PARSERS:
        raise ResourceFormatError(f"no RR2 reader for resource type {type_name}")
    return PARSERS[type_name](blob)
