import dataclasses
import struct

from pipeline.games.rrf.research.retail_layout import CURSOR_GROUP_IDS
from pipeline.tlc import pe_image, pe_resources, png_writer

CURSOR_TYPE = 1
GROUP_TYPE = 12
GROUP_HEADER = struct.Struct("<3H")
GROUP_ENTRY = struct.Struct("<4HIH")
GROUP_KIND = 2
HOT_SPOT = struct.Struct("<2H")
BITMAP_HEADER = struct.Struct("<IiiHHIIiiII")
PALETTE = bytes((0, 0, 0, 0, 255, 255, 255, 0))
KEY_PREFIX = "EXE"
OPAQUE = 255


class CursorError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class Cursor:
    width: int
    height: int
    hot_spot: tuple
    gray: bytes
    alpha: bytes

    def png(self):
        pixels = bytes(value for pair in zip(self.gray, self.alpha) for value in pair)
        return png_writer.encode(self.width, self.height, png_writer.COLOR_TYPE_GRAY_ALPHA, pixels)


def read_mask(blob, start, width, height):
    stride = (width + 31) // 32 * 4
    rows = []
    for row_index in reversed(range(height)):
        row = blob[start + row_index * stride : start + (row_index + 1) * stride]
        rows.append(bytes(row[ii >> 3] >> (7 - (ii & 7)) & 1 for ii in range(width)))
    return b"".join(rows), start + height * stride


def decode(blob):
    pixel_start = HOT_SPOT.size + BITMAP_HEADER.size + len(PALETTE)
    if len(blob) < pixel_start:
        raise CursorError("cursor is shorter than its header")
    hot_spot = HOT_SPOT.unpack_from(blob)
    header_size, width, double_height, planes, bit_count, compression = BITMAP_HEADER.unpack_from(blob, HOT_SPOT.size)[:6]
    if (header_size, planes, bit_count, compression) != (BITMAP_HEADER.size, 1, 1, 0):
        raise CursorError("cursor is not an uncompressed one-bit bitmap")
    if width <= 0 or double_height <= 0 or double_height % 2:
        raise CursorError(f"cursor is {width} x {double_height}")
    if blob[pixel_start - len(PALETTE) : pixel_start] != PALETTE:
        raise CursorError("cursor palette is not black and white")
    height = double_height // 2
    if hot_spot[0] >= width or hot_spot[1] >= height:
        raise CursorError(f"hot spot {hot_spot} is outside {width} x {height}")
    if len(blob) != pixel_start + (width + 31) // 32 * 4 * double_height:
        raise CursorError(f"cursor has {len(blob)} bytes")
    colors, mask_start = read_mask(blob, pixel_start, width, height)
    masks = read_mask(blob, mask_start, width, height)[0]
    if any(color and mask for color, mask in zip(colors, masks)):
        raise CursorError("cursor inverts the screen")
    return Cursor(
        width=width,
        height=height,
        hot_spot=hot_spot,
        gray=bytes(color * OPAQUE for color in colors),
        alpha=bytes(0 if mask else OPAQUE for mask in masks),
    )


def cursor_id(group):
    if len(group) != GROUP_HEADER.size + GROUP_ENTRY.size:
        raise CursorError("cursor group does not hold one cursor")
    if GROUP_HEADER.unpack_from(group) != (0, GROUP_KIND, 1):
        raise CursorError("resource is not a cursor group")
    return GROUP_ENTRY.unpack_from(group, GROUP_HEADER.size)[-1]


def decode_all(executable):
    resources = pe_resources.read(pe_image.PeImage(executable))
    groups = resources.get(GROUP_TYPE, {})
    if sorted(groups) != list(CURSOR_GROUP_IDS):
        raise CursorError(f"cursor groups {sorted(groups)}")
    return {
        f"{KEY_PREFIX}:{group_id}": decode(resources[CURSOR_TYPE][cursor_id(groups[group_id])])
        for group_id in CURSOR_GROUP_IDS
    }
