import struct

LIPS_VERSION = 2
LIPS_BLOCK_SIZE = 512
LIPS_HEADER = struct.Struct("<3h")
LIPS_ROW = struct.Struct("<3h")
MOUTH_MILLISECONDS = 125
LAST_EVENT_CODE = -1

SAM_EVENT_OFFSET = 2
PLACED_TALKER_EVENT_OFFSET = 1

SPEECH = "speech"
MUSIC = "music"
PLACED_EFFECT = "placed_effect"
CLIP = "clip"

MUSIC_NUMBERS = {
    "EMAIL": (3411,),
    "JOURNAL": (3201, 3202, 3203),
    "LAANTE": (3100, 3410),
    "MMIRROR": (19100, 19200, 19201, 19202, 19203),
    "PROGRESS": tuple(range(27000, 27006)),
    "RWMUSIC": (21910, 21911, 21912),
    "SCANTE": (3599,),
    "SCIENCE": (4001, 4002, 4003),
    "SIGNIN": (30200,),
    "SWMUSIC": tuple(range(10000, 10010)),
    "TURRET": (2000,),
}
MUSIC_KEYS = frozenset(f"{container}:{number}" for container, numbers in MUSIC_NUMBERS.items() for number in numbers)


class LipsFormatError(ValueError):
    pass


def parse_lips(blob):
    if len(blob) < LIPS_HEADER.size or len(blob) % LIPS_BLOCK_SIZE:
        raise LipsFormatError(f"LIPS: {len(blob)} bytes is not a whole number of {LIPS_BLOCK_SIZE}-byte blocks")
    version, drawn_for, row_count = LIPS_HEADER.unpack_from(blob)
    if version != LIPS_VERSION:
        raise LipsFormatError(f"LIPS: version {version}")
    if row_count <= 0:
        raise LipsFormatError(f"LIPS: row count {row_count}")
    rows_end = LIPS_HEADER.size + LIPS_ROW.size * row_count
    if rows_end > len(blob):
        raise LipsFormatError(f"LIPS: {row_count} rows run past the end of the record")
    if any(blob[rows_end:]):
        raise LipsFormatError(f"LIPS: nonzero bytes after the last row at offset {rows_end}")
    mouths = [row[0] for row in LIPS_ROW.iter_unpack(blob[LIPS_HEADER.size : rows_end])]
    if min(mouths) < 0:
        raise LipsFormatError(f"LIPS: negative mouth frame {min(mouths)}")
    return {"drawn_for": drawn_for, "mouths": mouths, "mouth_milliseconds": MOUTH_MILLISECONDS}


def mouth_events(mouths, event_offset, event_codes):
    last_event = event_codes.index(LAST_EVENT_CODE)
    return [min(mouth + event_offset, last_event) for mouth in mouths]


def placed_effect_numbers(compositions):
    return {entry["sound"] for composition in compositions for row in composition["rows"] for entry in row["sounds"]}


def role(key, lips_keys, effect_numbers):
    if key in lips_keys:
        return SPEECH
    if key in MUSIC_KEYS:
        return MUSIC
    if int(key.split(":")[1]) in effect_numbers:
        return PLACED_EFFECT
    return CLIP


def roles(sound_keys, lips_keys, compositions):
    effect_numbers = placed_effect_numbers(compositions)
    return {key: role(key, lips_keys, effect_numbers) for key in sound_keys}
