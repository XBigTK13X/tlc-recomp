import struct

VERSION = 1
SEQUENCE_MINIMUM = 1000
REGION_MAXIMUM = 1999

HEADER = struct.Struct("<3h")
ROW = struct.Struct("<6h")
SOUND_COUNT = struct.Struct("<h")
SOUND = struct.Struct("<2h")

SEQUENCE = "sequence"
SEQUENCE_REGION = "sequence_region"
REGION = "region"
END = "end"


class CompositionFormatError(ValueError):
    pass


def parse(blob):
    version, backdrop, row_count = _unpack(HEADER, blob, 0, "header")
    if version != VERSION:
        raise CompositionFormatError(f"composition version {version}")
    if backdrop < 0:
        raise CompositionFormatError(f"negative backdrop {backdrop}")
    if row_count <= 0:
        raise CompositionFormatError(f"composition has {row_count} rows")
    offset = HEADER.size + ROW.size * row_count
    rows = []
    for row_index in range(row_count):
        fields = _unpack(ROW, blob, HEADER.size + ROW.size * row_index, f"row {row_index}")
        sounds, offset = _sounds(blob, fields[5], offset, row_index)
        rows.append({**_row(row_index, fields), "sounds": sounds})
    _check_end_row(rows)
    if any(blob[offset:]):
        raise CompositionFormatError(f"nonzero bytes after the last row block at offset {offset}")
    return {"backdrop": backdrop or None, "palette": backdrop or None, "rows": rows}


def references(composition):
    rows = composition["rows"]
    pictures = [] if composition["backdrop"] is None else [composition["backdrop"]]
    palettes = [] if composition["palette"] is None else [composition["palette"]]
    pictures.extend(row["number"] for row in rows if row["kind"] in (SEQUENCE, SEQUENCE_REGION))
    sounds = [entry["sound"] for row in rows for entry in row["sounds"]]
    return {
        "ASEQ": list(dict.fromkeys(pictures)),
        "RRGB": palettes,
        "WAVE": list(dict.fromkeys(sounds)),
    }


def find_row(composition, lookup_number):
    for row_index, row in enumerate(composition["rows"]):
        if row["lookup_number"] == lookup_number:
            return row_index
    return None


def _unpack(layout, blob, offset, label):
    if offset + layout.size > len(blob):
        raise CompositionFormatError(f"{label} runs past the end of the record")
    return layout.unpack_from(blob, offset)


def _kind(number, row_index):
    if number >= SEQUENCE_MINIMUM:
        return SEQUENCE
    if number > 0:
        raise CompositionFormatError(f"row {row_index} has unknown number {number}")
    if number == 0:
        return END
    return REGION if number >= -REGION_MAXIMUM else SEQUENCE_REGION


def _row(row_index, fields):
    number, left, top, right, bottom, _sound_offset = fields
    kind = _kind(number, row_index)
    if kind == SEQUENCE and right < 0:
        raise CompositionFormatError(f"row {row_index} places a sequence with a negative right edge")
    rectangle = [left, top, abs(right), bottom]
    if rectangle[0] > rectangle[2] or rectangle[1] > rectangle[3]:
        raise CompositionFormatError(f"row {row_index} has an inverted rectangle {rectangle}")
    placed = kind == SEQUENCE and (left, top) != (0, 0)
    return {
        "kind": kind,
        "number": abs(number),
        "lookup_number": -number if number < 0 and right < 0 else number,
        "position": [left, top] if placed else None,
        "rectangle": rectangle,
    }


def _sounds(blob, offset, expected_offset, row_index):
    if offset == 0:
        return [], expected_offset
    if offset != expected_offset:
        raise CompositionFormatError(f"row {row_index} has its sounds at {offset} instead of {expected_offset}")
    label = f"sounds of row {row_index}"
    count = _unpack(SOUND_COUNT, blob, offset, label)[0]
    if count <= 0:
        raise CompositionFormatError(f"row {row_index} lists {count} sounds")
    offset += SOUND_COUNT.size
    sounds = []
    for _sound_index in range(count):
        sound, event = _unpack(SOUND, blob, offset, label)
        if sound <= 0 or event < 0:
            raise CompositionFormatError(f"row {row_index} has invalid sound {sound} at event {event}")
        sounds.append({"sound": sound, "event": event})
        offset += SOUND.size
    return sounds, offset


def _check_end_row(rows):
    for row_index, row in enumerate(rows[:-1]):
        if row["kind"] == END:
            raise CompositionFormatError(f"row {row_index} ends the composition before its last row")
