import struct

from pipeline.games.rrf import compression
from pipeline.games.rrf.df_container import COMPRESSED

ANIMATION = "animation"
CHARACTER = "character"
FONT = "font"
PALETTE = "palette"
PASSAGE_TABLE = "passage_table"
PICTURE = "picture"
SOUND = "sound"
SPEECH = "speech"
TEXT = "text"
TRACK = "track"

UNTAGGED = "XXXX"
SOUND_MAGIC = b"KWAV"
TRACK_MAGICS = (b"SNCM", b"SNC\0")
KIND_BY_MAGIC = {
    b"ANG\0": ANIMATION,
    b"CHR\0": CHARACTER,
    b"FNT0": FONT,
    b"KWAV": SOUND,
    b"P800": PICTURE,
    b"SNCM": TRACK,
    b"SNC\0": TRACK,
}

SPEECH_WITH_TRACK = 12
SPEECH_WITHOUT_TRACK = 8
PASSAGE_RECORD_SIZE = 7008
PASSAGE_RECORD_COUNT = 4
PASSAGE_TABLE_SIZE = PASSAGE_RECORD_SIZE * PASSAGE_RECORD_COUNT
TEXT_BYTES = frozenset((9, 10, 13, *range(32, 127)))

PALETTE_COLOR_COUNT = 256
PALETTE_SIZE = PALETTE_COLOR_COUNT * 3
BLACK = (0, 0, 0)
WHITE = (255, 255, 255)


class EntryError(ValueError):
    pass


def unpack(entry, label):
    payload = entry["payload"]
    if entry["flag"] == COMPRESSED and payload.startswith(compression.MAGIC):
        try:
            payload = compression.unpack(payload)
        except compression.CompressionError as error:
            raise EntryError(f"{label}: {error}") from error
    if len(payload) != entry["declared_size"]:
        raise EntryError(f"{label}: unpacks to {len(payload)} bytes, declares {entry['declared_size']}")
    return payload


def is_speech(payload):
    if len(payload) < SPEECH_WITH_TRACK:
        return False
    sound_offset, track_offset = struct.unpack_from("<II", payload)
    if payload[sound_offset : sound_offset + 4] != SOUND_MAGIC:
        return False
    if sound_offset == SPEECH_WITHOUT_TRACK:
        return True
    return sound_offset == SPEECH_WITH_TRACK and payload[track_offset : track_offset + 4] in TRACK_MAGICS


def untagged_kind(payload):
    if is_speech(payload):
        return SPEECH
    if len(payload) == PALETTE_SIZE:
        return PALETTE
    if len(payload) == PASSAGE_TABLE_SIZE:
        return PASSAGE_TABLE
    if payload and TEXT_BYTES.issuperset(payload):
        return TEXT
    return None


def kind_of(tag, payload, label):
    magic = payload[:4]
    if tag != UNTAGGED and magic != tag.encode("latin-1").ljust(4, b"\0"):
        raise EntryError(f"{label}: tagged {tag} but starts with {magic!r}")
    kind = KIND_BY_MAGIC.get(magic) or untagged_kind(payload)
    if kind is None:
        raise EntryError(f"{label}: unknown kind {tag}, {len(payload)} bytes starting with {magic!r}")
    return kind


def decode(entry, label):
    payload = unpack(entry, label)
    return {"kind": kind_of(entry["kind"], payload, label), "payload": payload}


def decode_container(container_entries, name):
    return {
        resource_id: decode(entry, f"{name}:{resource_id}") for resource_id, entry in container_entries.items()
    }


def read_palette(payload):
    if len(payload) != PALETTE_SIZE:
        raise EntryError(f"palette has {len(payload)} bytes, expected {PALETTE_SIZE}")
    colors = list(struct.iter_unpack("3B", payload))
    colors[0] = BLACK
    colors[-1] = WHITE
    return colors
