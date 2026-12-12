import struct

from pipeline.tlc import bitmap_font

FONT_TYPE = 0x9000
FIRST_CHAR = 0
LAST_CHAR = 255
HEADER_BYTES = 0x1A
OFFSET_WIDTH_WORD_POSITION = 0x10
SECTOR = 512


class FontFormatError(ValueError):
    pass


def parse(blob):
    if len(blob) < HEADER_BYTES:
        raise FontFormatError("FNT_ blob shorter than its header")
    font_type, first_char, last_char = struct.unpack_from("<HHH", blob, 0)
    if font_type != FONT_TYPE:
        raise FontFormatError(f"font type {font_type:#06x} is not {FONT_TYPE:#06x}")
    if (first_char, last_char) != (FIRST_CHAR, LAST_CHAR):
        raise FontFormatError(f"character range {first_char}..{last_char} is not {FIRST_CHAR}..{LAST_CHAR}")
    try:
        font = bitmap_font.parse(blob)
    except bitmap_font.FontFormatError as error:
        raise FontFormatError(str(error)) from error
    table_start = OFFSET_WIDTH_WORD_POSITION + struct.unpack_from("<H", blob, OFFSET_WIDTH_WORD_POSITION)[0] * 2
    table_end = table_start + (last_char - first_char + 3) * 2
    if len(blob) % SECTOR:
        raise FontFormatError("blob is not a multiple of 512 bytes")
    if any(blob[table_end:]):
        raise FontFormatError("non-zero bytes after the offset/width table")
    if len(blob) - table_end >= SECTOR:
        raise FontFormatError("padding spans a whole sector")
    return font


def parse_all(blobs):
    return {key: parse(blob) for key, blob in blobs.items()}
