import struct

TAF_MAGIC = b"JC\x00\x00"
TAF_VERSION = 1
HEADER_SIZE = 10
PALETTE_SIZE = 256
PALETTE_BYTES = PALETTE_SIZE * 3
FRAME_HEADER_SIZE = 18
FRAME_HEADER = struct.Struct("<HIIII")
COMPRESSION_RLE8 = 1
BACKDROP_WIDTH = 640
BACKDROP_HEIGHT = 480
SYSTEM_PALETTE_SLOTS = 10
FORCED_WHITE_SLOT = 0
FORCED_BLACK_SLOT = 255

DESCRIPTOR_BACKDROP_KIND = 10
DESCRIPTOR_PREFIX = struct.Struct("<IIII")
DESCRIPTOR_SIZE_FIELDS = struct.Struct("<III")
DESCRIPTOR_SIZE_OFFSET = 44
DESCRIPTOR_FRAME_TIME_OFFSET = 56


class GraphicsFormatError(ValueError):
    pass


class Backdrop:
    def __init__(self, width, height, palette, indices):
        self.width = width
        self.height = height
        self.palette = palette
        self.indices = indices

    def rgb_palette(self):
        return [tuple(self.palette[index * 3 : index * 3 + 3]) for index in range(PALETTE_SIZE)]


def runtime_palette(palette):
    realized = bytearray(palette)
    realized[FORCED_WHITE_SLOT * 3 : FORCED_WHITE_SLOT * 3 + 3] = b"\xff\xff\xff"
    realized[FORCED_BLACK_SLOT * 3 : FORCED_BLACK_SLOT * 3 + 3] = b"\x00\x00\x00"
    return bytes(realized)


def parse_header_prefix(blob):
    if len(blob) < HEADER_SIZE + PALETTE_BYTES + FRAME_HEADER_SIZE:
        raise GraphicsFormatError("backdrop is shorter than its header, palette, and frame header")
    if blob[:4] != TAF_MAGIC:
        raise GraphicsFormatError("backdrop does not start with the JC magic")
    version, frame_count = struct.unpack_from("<HI", blob, 4)
    if version != TAF_VERSION:
        raise GraphicsFormatError(f"backdrop version {version} is not {TAF_VERSION}")
    palette = bytes(blob[HEADER_SIZE : HEADER_SIZE + PALETTE_BYTES])
    return frame_count, palette


def parse_header(blob):
    frame_count, palette = parse_header_prefix(blob)
    if frame_count != 1:
        raise GraphicsFormatError(f"backdrop holds {frame_count} frames, not 1")
    return frame_count, palette


def decode_rle8(data, width, height):
    pixels = bytearray(width * height)
    cursor = 0
    row = 0
    column = 0
    total = len(data)
    while True:
        if cursor + 2 > total:
            raise GraphicsFormatError("RLE data ends before the end-of-bitmap code")
        count = data[cursor]
        value = data[cursor + 1]
        cursor += 2
        if count:
            if row >= height or column + count > width:
                raise GraphicsFormatError("RLE run leaves the image")
            start = row * width + column
            pixels[start : start + count] = bytes([value]) * count
            column += count
        elif value == 0:
            row += 1
            column = 0
        elif value == 1:
            if cursor != total:
                raise GraphicsFormatError("RLE data continues after the end-of-bitmap code")
            return bytes(pixels)
        elif value == 2:
            raise GraphicsFormatError("RLE delta codes are not allowed")
        else:
            padded = value + (value & 1)
            if cursor + padded > total:
                raise GraphicsFormatError("RLE literal run is cut off")
            if row >= height or column + value > width:
                raise GraphicsFormatError("RLE literal run leaves the image")
            start = row * width + column
            pixels[start : start + value] = data[cursor : cursor + value]
            cursor += padded
            column += value


def flip_rows(pixels, width, height):
    rows = [pixels[row * width : (row + 1) * width] for row in range(height)]
    return b"".join(reversed(rows))


def parse_backdrop(blob):
    _, palette = parse_header(blob)
    planes, width, height, size, compression = FRAME_HEADER.unpack_from(blob, HEADER_SIZE + PALETTE_BYTES)
    if planes != 1:
        raise GraphicsFormatError(f"backdrop frame planes {planes} is not 1")
    if compression != COMPRESSION_RLE8:
        raise GraphicsFormatError(f"backdrop compression {compression} is not RLE8")
    if width <= 0 or height <= 0:
        raise GraphicsFormatError(f"backdrop size {width}x{height} is not positive")
    start = HEADER_SIZE + PALETTE_BYTES + FRAME_HEADER_SIZE
    if len(blob) != start + size:
        raise GraphicsFormatError(f"backdrop holds {len(blob) - start} data bytes, its frame header says {size}")
    bottom_up = decode_rle8(blob[start:], width, height)
    return Backdrop(width, height, palette, flip_rows(bottom_up, width, height))


def parse_descriptor(descriptor):
    if descriptor is None:
        raise GraphicsFormatError("backdrop has no descriptor")
    if len(descriptor) < DESCRIPTOR_FRAME_TIME_OFFSET + 4:
        raise GraphicsFormatError("backdrop descriptor is too short")
    version, kind, _, _ = DESCRIPTOR_PREFIX.unpack_from(descriptor, 0)
    if version != 0x10001 or kind != DESCRIPTOR_BACKDROP_KIND:
        raise GraphicsFormatError("descriptor is not a backdrop descriptor")
    width, height, depth = DESCRIPTOR_SIZE_FIELDS.unpack_from(descriptor, DESCRIPTOR_SIZE_OFFSET)
    (frame_time,) = struct.unpack_from("<I", descriptor, DESCRIPTOR_FRAME_TIME_OFFSET)
    return {"width": width, "height": height, "depth": depth, "frame_time": frame_time}


def check_descriptor(backdrop, descriptor):
    fields = parse_descriptor(descriptor)
    if fields["depth"] != 8:
        raise GraphicsFormatError(f"backdrop descriptor depth {fields['depth']} is not 8")
    if fields["width"] not in (0, backdrop.width) or fields["height"] not in (0, backdrop.height):
        raise GraphicsFormatError("backdrop descriptor size disagrees with the frame header")
    return fields


def decode_all(loaded):
    backdrops = {}
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            if kind != "BCK":
                continue
            backdrop = parse_backdrop(entry["payload"])
            check_descriptor(backdrop, entry["descriptor"])
            backdrops[f"{library_name}:{resource_id}"] = backdrop
    return backdrops
