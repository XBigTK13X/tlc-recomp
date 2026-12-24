import struct

from pipeline.games.rrs import compositions, palettes, sequences, sounds, texts
from pipeline.games.rrs.research.retail_layout import CURSOR_GROUP_IDS
from pipeline.tlc import bitmap_font, cursors, sound

FONT_CHARACTERS = (0, 255)
SOUND_FORMAT = (1, 8)


class UnknownResourceTypeError(ValueError):
    pass


class ResourceFormatError(ValueError):
    pass


def require_zero_tail(blob, offset, label):
    if any(blob[offset:]):
        raise ResourceFormatError(f"{label}: nonzero bytes after the payload at offset {offset}")


def font_size(blob):
    offset_width_start = 16 + struct.unpack_from("<H", blob, 16)[0] * 2
    return offset_width_start + (FONT_CHARACTERS[1] - FONT_CHARACTERS[0] + 3) * 2


def parse_font(blob):
    font = bitmap_font.parse(blob)
    characters = (font["metrics"]["first_char"], font["metrics"]["last_char"])
    if characters != FONT_CHARACTERS:
        raise ResourceFormatError(f"NFNT: characters {characters}, but the tables are indexed by character code")
    require_zero_tail(blob, font_size(blob), "NFNT")
    return font


def parse_sound(blob):
    info = sound.inspect(blob)
    if (info["channels"], info["bits"]) != SOUND_FORMAT:
        raise ResourceFormatError(f"WAVE: {sound.format_key(info)} is not 8-bit mono")
    riff = sound.riff_bytes(blob)
    require_zero_tail(blob, len(riff), "WAVE")
    return {**info, "riff": riff}


READERS = {
    "ASEQ": sequences.parse,
    "COMB": compositions.parse,
    "RRGB": palettes.parse,
    "NFNT": parse_font,
    "WAVE": parse_sound,
    "LIPS": sounds.parse_lips,
    "TEXT": texts.parse,
}


def reader(type_name):
    if type_name in READERS:
        return READERS[type_name]
    raise UnknownResourceTypeError(f"unknown resource type {type_name}")


def parse(type_name, blob):
    return reader(type_name)(blob)


def require_known(type_names):
    unknown = sorted(set(type_names) - set(READERS))
    if unknown:
        raise UnknownResourceTypeError(f"unknown resource type {', '.join(unknown)}")


def read_cursors(executable):
    return cursors.decode_groups(executable, CURSOR_GROUP_IDS)
