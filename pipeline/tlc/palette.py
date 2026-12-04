PALETTE_ENTRY_COUNT = 256
RRGB_ENTRY_SIZE = 6
RRGB_SIZE = PALETTE_ENTRY_COUNT * RRGB_ENTRY_SIZE


class PaletteFormatError(ValueError):
    pass


def parse(blob):
    if len(blob) < RRGB_SIZE:
        raise PaletteFormatError(f"RRGB blob has {len(blob)} bytes, need {RRGB_SIZE}")
    return [
        (blob[ii * RRGB_ENTRY_SIZE + 1], blob[ii * RRGB_ENTRY_SIZE + 3], blob[ii * RRGB_ENTRY_SIZE + 5])
        for ii in range(PALETTE_ENTRY_COUNT)
    ]


def to_bytes(colors):
    if len(colors) != PALETTE_ENTRY_COUNT:
        raise PaletteFormatError(f"palette has {len(colors)} entries")
    return bytes(channel for color in colors for channel in color)
