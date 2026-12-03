import struct


def parse_nfnt_font(blob):
    if len(blob) < 26:
        return None

    (
        font_type,
        first_char,
        last_char,
        wid_max,
        kern_max,
        n_descent,
        f_rect_width,
        f_rect_height,
        ow_tl_offset,
        ascent,
        descent,
        leading,
        row_words,
    ) = struct.unpack("<HHHHhhHHHHHHH", blob[:26])

    row_bytes = row_words * 2
    image_bytes_len = row_bytes * f_rect_height
    char_count = last_char - first_char + 1
    ow_table_offset = 16 + ow_tl_offset * 2
    loc_entries = char_count + 3
    loc_table_offset = ow_table_offset - loc_entries * 2

    if loc_table_offset < 26 or len(blob) < loc_table_offset + loc_entries * 2:
        return None

    bit_image = blob[26 : 26 + image_bytes_len]
    locations = [
        struct.unpack(
            "<H", blob[loc_table_offset + ii * 2 : loc_table_offset + (ii + 1) * 2]
        )[0]
        for ii in range(loc_entries)
    ]

    ow_entries = []
    for ii in range(loc_entries):
        entry_off = ow_table_offset + ii * 2
        if entry_off + 2 <= len(blob):
            ow_val = struct.unpack("<H", blob[entry_off : entry_off + 2])[0]
        else:
            ow_val = 0xFFFF
        ow_entries.append(ow_val)

    glyphs = []
    for ii in range(char_count):
        char_code = first_char + ii
        start_bit = locations[ii]
        end_bit = locations[ii + 1]
        bitmap_width = max(0, end_bit - start_bit)
        ow_val = ow_entries[ii]
        if ow_val == 0xFFFF:
            glyph_offset = 0
            advance_width = bitmap_width
        else:
            glyph_offset = ow_val & 0xFF
            advance_width = (ow_val >> 8) & 0xFF

        if bitmap_width == 0 and advance_width == 0:
            continue

        glyphs.append(
            {
                "char_code": char_code,
                "char": chr(char_code) if 32 <= char_code <= 126 else "",
                "start_bit": start_bit,
                "bitmap_width": bitmap_width,
                "glyph_offset": glyph_offset,
                "advance_width": advance_width,
            }
        )

    cols = 16
    cell_width = max(1, f_rect_width)
    cell_height = max(1, f_rect_height)
    rows = max(1, (len(glyphs) + cols - 1) // cols)
    atlas_width = cols * cell_width
    atlas_height = rows * cell_height
    atlas_pixels = bytearray(atlas_width * atlas_height)

    for glyph_idx, glyph in enumerate(glyphs):
        grid_col = glyph_idx % cols
        grid_row = glyph_idx // cols
        dest_x = grid_col * cell_width
        dest_y = grid_row * cell_height
        glyph["atlas_x"] = dest_x
        glyph["atlas_y"] = dest_y

        copy_width = min(glyph["bitmap_width"], cell_width)
        start_bit = glyph["start_bit"]
        for row_idx in range(cell_height):
            row_base = row_idx * row_bytes
            for col_idx in range(copy_width):
                bit_pos = start_bit + col_idx
                byte_idx = row_base + (bit_pos >> 3)
                bit_mask = 0x80 >> (bit_pos & 7)
                if byte_idx < len(bit_image) and (bit_image[byte_idx] & bit_mask):
                    atlas_pixels[
                        (dest_y + row_idx) * atlas_width + dest_x + col_idx
                    ] = 1

    return {
        "font_type": font_type,
        "first_char": first_char,
        "last_char": last_char,
        "wid_max": wid_max,
        "kern_max": kern_max,
        "n_descent": n_descent,
        "f_rect_width": f_rect_width,
        "f_rect_height": f_rect_height,
        "ascent": ascent,
        "descent": descent,
        "leading": leading,
        "atlas_width": atlas_width,
        "atlas_height": atlas_height,
        "atlas_pixels": bytes(atlas_pixels),
        "glyphs": glyphs,
    }
