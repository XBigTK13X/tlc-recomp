PALETTE_ENTRY_COUNT = 256
RRGB_ENTRY_SIZE = 6
RRGB_SIZE = PALETTE_ENTRY_COUNT * RRGB_ENTRY_SIZE
LOW_BYTE = 0
HIGH_BYTE = 1
WINDOWS_LOW_COLORS = (
    (0, 0, 0),
    (128, 0, 0),
    (0, 128, 0),
    (128, 128, 0),
    (0, 0, 128),
    (128, 0, 128),
    (0, 128, 128),
    (192, 192, 192),
    (192, 220, 192),
    (166, 202, 240),
)
WINDOWS_HIGH_COLORS = (
    (255, 251, 240),
    (160, 160, 164),
    (128, 128, 128),
    (255, 0, 0),
    (0, 255, 0),
    (255, 255, 0),
    (0, 0, 255),
    (255, 0, 255),
    (0, 255, 255),
    (255, 255, 255),
)


class PaletteFormatError(ValueError):
    pass


def parse(blob, color_byte=HIGH_BYTE):
    if len(blob) < RRGB_SIZE:
        raise PaletteFormatError(f"RRGB blob has {len(blob)} bytes, need {RRGB_SIZE}")
    return [
        tuple(blob[ii * RRGB_ENTRY_SIZE + channel * 2 + color_byte] for channel in range(3))
        for ii in range(PALETTE_ENTRY_COUNT)
    ]


def with_windows_colors(colors):
    return [*WINDOWS_LOW_COLORS, *colors[len(WINDOWS_LOW_COLORS) : -len(WINDOWS_HIGH_COLORS)], *WINDOWS_HIGH_COLORS]


def to_bytes(colors):
    if len(colors) != PALETTE_ENTRY_COUNT:
        raise PaletteFormatError(f"palette has {len(colors)} entries")
    return bytes(channel for color in colors for channel in color)
