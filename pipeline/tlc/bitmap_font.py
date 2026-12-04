import struct

HEADER_FORMAT = "<HHHHhhHHHHHHH"
HEADER_SIZE = struct.calcsize(HEADER_FORMAT)
HEADER_FIELDS = (
    "font_type",
    "first_char",
    "last_char",
    "width_max",
    "kern_max",
    "negative_descent",
    "rect_width",
    "rect_height",
    "offset_width_table_offset",
    "ascent",
    "descent",
    "leading",
    "row_words",
)
MISSING_ENTRY = 0xFFFF
INK = 255


class FontFormatError(ValueError):
    pass


def parse(blob):
    if len(blob) < HEADER_SIZE:
        raise FontFormatError("NFNT blob shorter than its header")
    header = dict(zip(HEADER_FIELDS, struct.unpack_from(HEADER_FORMAT, blob, 0)))
    first_char = header["first_char"]
    last_char = header["last_char"]
    if last_char < first_char or last_char > 255:
        raise FontFormatError(f"bad character range {first_char}..{last_char}")
    char_count = last_char - first_char + 1
    table_entry_count = char_count + 2
    row_bytes = header["row_words"] * 2
    strike_end = HEADER_SIZE + row_bytes * header["rect_height"]
    offset_width_start = 16 + header["offset_width_table_offset"] * 2
    location_start = offset_width_start - table_entry_count * 2
    if location_start != strike_end:
        raise FontFormatError(f"location table at {location_start} does not follow the strike ending at {strike_end}")
    if offset_width_start + table_entry_count * 2 > len(blob):
        raise FontFormatError("offset/width table outside blob")
    locations = struct.unpack_from(f"<{table_entry_count}H", blob, location_start)
    offset_widths = struct.unpack_from(f"<{table_entry_count}H", blob, offset_width_start)
    strike_width = row_bytes * 8
    glyphs = []
    for ii in range(char_count):
        start_bit = locations[ii]
        end_bit = locations[ii + 1]
        if end_bit < start_bit or end_bit > strike_width:
            raise FontFormatError(f"glyph {first_char + ii} spans bits {start_bit}..{end_bit} outside strike")
        entry = offset_widths[ii]
        glyphs.append(
            {
                "code": first_char + ii,
                "atlas_x": start_bit,
                "width": end_bit - start_bit,
                "left_offset": entry & 0xFF if entry != MISSING_ENTRY else 0,
                "advance": entry >> 8 if entry != MISSING_ENTRY else 0,
                "missing": entry == MISSING_ENTRY,
            }
        )
    atlas = _expand_strike(blob[HEADER_SIZE:strike_end], row_bytes, header["rect_height"])
    metrics = {key: header[key] for key in HEADER_FIELDS if key not in ("offset_width_table_offset", "row_words")}
    metrics["fallback_code"] = (last_char - 1) & 0xFF
    return {
        "metrics": metrics,
        "glyphs": glyphs,
        "atlas_width": strike_width,
        "atlas_height": header["rect_height"],
        "atlas": atlas,
    }


def _expand_strike(strike, row_bytes, height):
    pixels = bytearray(row_bytes * 8 * height)
    for row in range(height):
        row_base = row * row_bytes
        pixel_base = row * row_bytes * 8
        for byte_index in range(row_bytes):
            value = strike[row_base + byte_index]
            if value == 0:
                continue
            for bit in range(8):
                if value & (0x80 >> bit):
                    pixels[pixel_base + byte_index * 8 + bit] = INK
    return bytes(pixels)


def glyph_for(font, code):
    metrics = font["metrics"]
    glyph_index = code - metrics["first_char"]
    if 0 <= glyph_index < len(font["glyphs"]) and not font["glyphs"][glyph_index]["missing"]:
        return font["glyphs"][glyph_index]
    return font["glyphs"][metrics["fallback_code"] - metrics["first_char"]]


def measure(font, text):
    return sum(glyph_for(font, code)["advance"] for code in text.encode("latin-1"))


def render(font, text):
    metrics = font["metrics"]
    width = max(1, measure(font, text) + max(0, -metrics["kern_max"]))
    height = font["atlas_height"]
    pixels = bytearray(width * height)
    pen_x = max(0, -metrics["kern_max"])
    for code in text.encode("latin-1"):
        glyph = glyph_for(font, code)
        draw_x = pen_x + metrics["kern_max"] + glyph["left_offset"]
        for row in range(height):
            source_base = row * font["atlas_width"] + glyph["atlas_x"]
            for column in range(glyph["width"]):
                target_x = draw_x + column
                if 0 <= target_x < width and font["atlas"][source_base + column]:
                    pixels[row * width + target_x] = INK
        pen_x += glyph["advance"]
    return width, height, bytes(pixels)
