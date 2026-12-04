import struct
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"
COLOR_TYPE_GRAY = 0
COLOR_TYPE_RGB = 2
COLOR_TYPE_INDEXED = 3
COLOR_TYPE_GRAY_ALPHA = 4
CHANNELS = {COLOR_TYPE_GRAY: 1, COLOR_TYPE_RGB: 3, COLOR_TYPE_INDEXED: 1, COLOR_TYPE_GRAY_ALPHA: 2}


def _chunk(chunk_type, payload):
    checksum = zlib.crc32(chunk_type + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + chunk_type + payload + struct.pack(">I", checksum)


def encode(width, height, color_type, pixel_bytes, palette_bytes=None):
    stride = width * CHANNELS[color_type]
    if len(pixel_bytes) != stride * height:
        raise ValueError(f"expected {stride * height} pixel bytes, got {len(pixel_bytes)}")
    raw = bytearray()
    for row in range(height):
        raw.append(0)
        raw.extend(pixel_bytes[row * stride : (row + 1) * stride])
    chunks = [SIGNATURE, _chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0))]
    if color_type == COLOR_TYPE_INDEXED:
        chunks.append(_chunk(b"PLTE", palette_bytes))
    chunks.append(_chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
    chunks.append(_chunk(b"IEND", b""))
    return b"".join(chunks)


def encode_l8(width, height, values):
    return encode(width, height, COLOR_TYPE_GRAY, values)


def encode_la8(width, height, values, alpha):
    interleaved = bytearray(len(values) * 2)
    interleaved[0::2] = values
    interleaved[1::2] = alpha
    return encode(width, height, COLOR_TYPE_GRAY_ALPHA, bytes(interleaved))


def encode_rgb(width, height, rgb_bytes):
    return encode(width, height, COLOR_TYPE_RGB, rgb_bytes)


def encode_indexed(width, height, indices, palette_bytes):
    return encode(width, height, COLOR_TYPE_INDEXED, indices, palette_bytes)


def write(path, png_bytes):
    with open(path, "wb") as file_handle:
        file_handle.write(png_bytes)
