from pipeline.games.rrs.research.retail_layout import PALETTE_KEPT_RANGES
from pipeline.tlc import palette


def parse(blob):
    if len(blob) != palette.RRGB_SIZE:
        raise palette.PaletteFormatError(f"RRGB blob has {len(blob)} bytes, not {palette.RRGB_SIZE}")
    return palette.with_windows_colors(palette.parse(blob, palette.LOW_BYTE))


def after_sign_in(colors, sign_in_colors):
    kept = list(colors)
    for start, end in PALETTE_KEPT_RANGES:
        kept[start:end] = sign_in_colors[start:end]
    return kept
