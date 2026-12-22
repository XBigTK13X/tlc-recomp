import dataclasses
import struct

MAGIC = b"P800"
HEADER = struct.Struct("<4sHHBBH")
HEADER_SIZE = HEADER.size
ENCODING_RAW = 0
ENCODING_RUNS = 2
REPEAT_FLAG = 0x80
COUNT_MASK = 0x7F
DWORD_SIZE = 4
PALETTE_BLOCK_SIZE = 100

SHARED_IDS = range(5000, 5100)
SCREEN_PALETTE_RANGES = (
    (range(704, 705), 700),
    (range(705, 706), 701),
    (range(706, 707), 702),
    (range(707, 708), 703),
    (range(708, 714), None),
    (range(800, 803), 803),
    (range(900, 907), 3900),
    (range(907, 910), 500),
    (range(911, 920), 1900),
    (range(920, 933), 2900),
    (range(933, 942), 4900),
)


class PictureError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class Picture:
    width: int
    height: int
    transparent_index: int
    encoding: int
    indices: bytes
    size: int

    def alpha(self):
        table = bytes(0 if index == self.transparent_index else 255 for index in range(256))
        return self.indices.translate(table)


def read_raw(payload, start, width, height):
    end = start + width * height
    if end > len(payload):
        raise PictureError(f"raw pixels need {end - start} bytes, {len(payload) - start} are left")
    return payload[start:end], end


def read_row(payload, cursor, end, width):
    row = bytearray()
    while len(row) < width:
        if cursor >= end:
            raise PictureError("row data is cut off")
        control = payload[cursor]
        count = control & COUNT_MASK
        cursor += 1
        if count == 0:
            raise PictureError("run has no pixels")
        size = 1 if control & REPEAT_FLAG else count
        if cursor + size > end:
            raise PictureError("run is cut off")
        run = payload[cursor : cursor + size]
        row += run * count if control & REPEAT_FLAG else run
        cursor += size
    if len(row) != width:
        raise PictureError(f"row holds {len(row)} pixels, the picture is {width} wide")
    return row, cursor


def read_runs(payload, start, width, height):
    table = struct.Struct(f"<{height + 1}I")
    if start + table.size > len(payload):
        raise PictureError("row table is cut off")
    size, *row_offsets = table.unpack_from(payload, start)
    end = start + size
    if end > len(payload):
        raise PictureError(f"run data declares {size} bytes, {len(payload) - start} are left")
    cursor = start + table.size
    indices = bytearray()
    for row_index, row_offset in enumerate(row_offsets):
        if start + row_offset != cursor:
            raise PictureError(f"row {row_index} starts at {row_offset}, the data is at {cursor - start}")
        row, cursor = read_row(payload, cursor, end, width)
        indices += row
    if cursor != end:
        raise PictureError(f"run data ends at {cursor - start}, declares {size}")
    return bytes(indices), end


def read_at(payload, start):
    if start + HEADER_SIZE > len(payload):
        raise PictureError("picture header is cut off")
    magic, width, height, transparent_index, encoding, reserved = HEADER.unpack_from(payload, start)
    if magic != MAGIC:
        raise PictureError(f"picture starts with {magic!r}")
    if reserved:
        raise PictureError(f"picture header ends with {reserved}, not 0")
    if encoding not in (ENCODING_RAW, ENCODING_RUNS):
        raise PictureError(f"picture encoding {encoding} is not drawn by the game")
    data_start = start + HEADER_SIZE
    if width == 0 and height == 0:
        return Picture(0, 0, transparent_index, encoding, b"", HEADER_SIZE)
    if width == 0 or height == 0:
        raise PictureError(f"picture size {width}x{height} has no pixels")
    read_pixels = read_raw if encoding == ENCODING_RAW else read_runs
    indices, end = read_pixels(payload, data_start, width, height)
    return Picture(width, height, transparent_index, encoding, bytes(indices), end - start)


def decode(payload):
    picture = read_at(payload, 0)
    if picture.size != len(payload):
        raise PictureError(f"picture ends at {picture.size}, the payload has {len(payload)} bytes")
    return picture


def palette_id(resource_id, palette_ids):
    if resource_id in SHARED_IDS:
        return None
    for resource_ids, screen_palette_id in SCREEN_PALETTE_RANGES:
        if resource_id in resource_ids:
            return screen_palette_id
    block_start = resource_id - resource_id % PALETTE_BLOCK_SIZE
    return max((known_id for known_id in palette_ids if block_start <= known_id <= resource_id), default=None)
