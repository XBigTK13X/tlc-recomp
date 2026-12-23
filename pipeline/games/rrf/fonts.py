import struct

MAGIC = b"FNT0"
GLYPH_COUNT = 256
HEADER = struct.Struct(f"<4sH{GLYPH_COUNT}H{GLYPH_COUNT}H")
INK = 255


class FontError(ValueError):
    pass


def row_size(width):
    return (width + 7) // 8


def read_glyph(rows, width, height):
    stride = row_size(width)
    glyph_rows = []
    for row_index in range(height):
        row = rows[row_index * stride : (row_index + 1) * stride]
        glyph_rows.append(bytes(INK if row[ii >> 3] & (0x80 >> (ii & 7)) else 0 for ii in range(width)))
    return glyph_rows


def font_metrics(widths, height):
    return {
        "font_type": 0,
        "first_char": 0,
        "last_char": GLYPH_COUNT - 1,
        "width_max": max(widths),
        "kern_max": 0,
        "negative_descent": 0,
        "rect_width": max(widths),
        "rect_height": height,
        "ascent": height,
        "descent": 0,
        "leading": 0,
        "fallback_code": 0,
    }


def decode(payload):
    if len(payload) < HEADER.size:
        raise FontError("font is shorter than its header")
    magic, height, *tables = HEADER.unpack_from(payload)
    if magic != MAGIC:
        raise FontError(f"font starts with {magic!r}")
    widths, offsets = tables[:GLYPH_COUNT], tables[GLYPH_COUNT:]
    if not height or not any(widths):
        raise FontError("font has no glyphs")
    glyphs = []
    atlas_rows = [[] for _ in range(height)]
    atlas_x = 0
    cursor = HEADER.size
    for code, (width, offset) in enumerate(zip(widths, offsets)):
        start = HEADER.size + offset
        if width and start != cursor:
            raise FontError(f"glyph {code} starts at {start}, expected {cursor}")
        end = cursor + row_size(width) * height
        if end > len(payload):
            raise FontError(f"glyph {code} runs past the end")
        for atlas_row, glyph_row in zip(atlas_rows, read_glyph(payload[cursor:end], width, height)):
            atlas_row.append(glyph_row)
        glyphs.append(
            {"code": code, "atlas_x": atlas_x, "width": width, "left_offset": 0, "advance": width, "missing": False}
        )
        atlas_x += width
        cursor = end
    if cursor != len(payload):
        raise FontError(f"{len(payload) - cursor} bytes after the last glyph")
    return {
        "metrics": font_metrics(widths, height),
        "glyphs": glyphs,
        "atlas_width": atlas_x,
        "atlas_height": height,
        "atlas": b"".join(b"".join(row) for row in atlas_rows),
    }
