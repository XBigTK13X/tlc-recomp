import struct
import zlib


WINDOWS_STATIC_HIGH = [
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
]


def parse_rrgb_palette(blob):
    if len(blob) < 1536:
        return None
    palette = []
    for ii in range(256):
        entry_off = ii * 6
        red_hi = blob[entry_off + 1]
        green_hi = blob[entry_off + 3]
        blue_hi = blob[entry_off + 5]
        palette.append((red_hi, green_hi, blue_hi))
    for offset_idx, static_rgb in enumerate(WINDOWS_STATIC_HIGH):
        palette[246 + offset_idx] = static_rgb
    return palette


def parse_pmap_bitmap(blob):
    if len(blob) < 4:
        return None
    width, height = struct.unpack("<HH", blob[:4])
    pixel_count = width * height
    if width == 0 or height == 0 or len(blob) < 4 + pixel_count:
        return None
    return {
        "width": width,
        "height": height,
        "pixels": blob[4 : 4 + pixel_count],
    }


def make_png_chunk(chunk_type, chunk_data):
    crc_val = zlib.crc32(chunk_type + chunk_data) & 0xFFFFFFFF
    return (
        struct.pack(">I", len(chunk_data))
        + chunk_type
        + chunk_data
        + struct.pack(">I", crc_val)
    )


def write_indexed_png(out_path, width, height, pixels, palette, transparent_zero=True):
    ihdr_data = struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0)
    plte_bytes = bytearray()
    for rgb_tuple in palette[:256]:
        plte_bytes.extend(rgb_tuple)

    chunks = [
        b"\x89PNG\r\n\x1a\n",
        make_png_chunk(b"IHDR", ihdr_data),
        make_png_chunk(b"PLTE", bytes(plte_bytes)),
    ]
    if transparent_zero:
        chunks.append(make_png_chunk(b"tRNS", b"\x00"))

    raw_rows = bytearray()
    for row_idx in range(height):
        row_start = row_idx * width
        raw_rows.append(0)
        raw_rows.extend(pixels[row_start : row_start + width])

    idat_data = zlib.compress(bytes(raw_rows), level=6)
    chunks.append(make_png_chunk(b"IDAT", idat_data))
    chunks.append(make_png_chunk(b"IEND", b""))

    with open(out_path, "wb") as file_handle:
        file_handle.write(b"".join(chunks))
