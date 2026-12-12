import struct

PALETTE_ENTRY_COUNT = 256
PALETTE_ENTRY_SIZE = 3
PALETTE_COLOR_BYTES = PALETTE_ENTRY_COUNT * PALETTE_ENTRY_SIZE
PALETTE_BLOB_SIZE = 1024

IMAGE_ROW_BYTES_OFFSET = 4
IMAGE_RECT_OFFSET = 6
IMAGE_PACKING_OFFSET = 0x10
IMAGE_HEIGHT_OFFSET = 0x2E
IMAGE_WIDTH_OFFSET = 0x30
IMAGE_DATA_OFFSET = 0x32
IMAGE_HEADER_SIZE = IMAGE_DATA_OFFSET
ROW_BYTES_PIXMAP_FLAG = 0x8000
ROW_BYTES_MASK = 0x7FFF

COMMAND_END_OF_ROW = 0
COMMAND_END_OF_IMAGE = 1
COMMAND_DELTA = 2
CONTAINER_PAD = 512


class GraphicsFormatError(ValueError):
    pass


class StillImage:
    def __init__(self, width, height, left, top, packed, indices, covered, skip_count, size):
        self.width = width
        self.height = height
        self.left = left
        self.top = top
        self.packed = packed
        self.indices = indices
        self.covered = covered
        self.skip_count = skip_count
        self.size = size


def parse_palette(blob):
    if len(blob) != PALETTE_BLOB_SIZE:
        raise GraphicsFormatError(f"RRGB blob has {len(blob)} bytes, need {PALETTE_BLOB_SIZE}")
    if any(blob[PALETTE_COLOR_BYTES:]):
        raise GraphicsFormatError("RRGB bytes after the 256 colors are not zero")
    return [
        (blob[ii * PALETTE_ENTRY_SIZE], blob[ii * PALETTE_ENTRY_SIZE + 1], blob[ii * PALETTE_ENTRY_SIZE + 2])
        for ii in range(PALETTE_ENTRY_COUNT)
    ]


def parse_header(blob):
    if len(blob) < IMAGE_HEADER_SIZE:
        raise GraphicsFormatError(f"GGGG blob has {len(blob)} bytes, header needs {IMAGE_HEADER_SIZE}")
    row_bytes_field, left, top, right, bottom = struct.unpack_from("<Hhhhh", blob, IMAGE_ROW_BYTES_OFFSET)
    height, width = struct.unpack_from("<HH", blob, IMAGE_HEIGHT_OFFSET)
    if not row_bytes_field & ROW_BYTES_PIXMAP_FLAG:
        raise GraphicsFormatError("row bytes field lacks the 0x8000 flag")
    row_bytes = row_bytes_field & ROW_BYTES_MASK
    if width <= 0 or height <= 0:
        raise GraphicsFormatError(f"image size {width}x{height} is empty")
    if right - left != width or bottom - top != height:
        raise GraphicsFormatError(f"rect ({left},{top},{right},{bottom}) disagrees with size {width}x{height}")
    if row_bytes != width:
        raise GraphicsFormatError(f"row bytes {row_bytes} differ from width {width}")
    packing = struct.unpack_from("<H", blob, IMAGE_PACKING_OFFSET)[0]
    return {
        "width": width,
        "height": height,
        "left": left,
        "top": top,
        "row_bytes": row_bytes,
        "packed": packing != 0,
    }


def is_still(blob):
    try:
        parse_header(blob)
    except GraphicsFormatError:
        return False
    return True


def decode_packed(blob, width, height):
    indices = bytearray(width * height)
    covered = bytearray(width * height)
    length = len(blob)
    cursor = IMAGE_DATA_OFFSET
    line_start = 0
    write = 0
    skip_count = 0
    total = width * height
    while True:
        if cursor + 2 > length:
            raise GraphicsFormatError("packed stream ended without an end-of-image command")
        count = blob[cursor]
        value = blob[cursor + 1]
        cursor += 2
        if count:
            write = _store(indices, covered, write, line_start, width, total, bytes((value,)) * count)
        elif value == COMMAND_END_OF_ROW:
            line_start += width
            write = line_start
        elif value == COMMAND_END_OF_IMAGE:
            break
        elif value == COMMAND_DELTA:
            if cursor + 2 > length:
                raise GraphicsFormatError("delta command truncated")
            delta_x = blob[cursor]
            delta_y = blob[cursor + 1]
            cursor += 2
            write += delta_y * width + delta_x
            line_start += delta_y * width
            skip_count += 1
            if write > total or line_start > total:
                raise GraphicsFormatError("delta command leaves the image")
        else:
            end = cursor + value
            if end > length:
                raise GraphicsFormatError("literal run truncated")
            write = _store(indices, covered, write, line_start, width, total, blob[cursor:end])
            cursor = end + (value & 1)
            if cursor > length:
                raise GraphicsFormatError("literal run padding truncated")
    if line_start != total:
        raise GraphicsFormatError(f"packed stream ended at row {line_start // width}, expected {height}")
    return bytes(indices), bytes(covered), skip_count, cursor


def _store(indices, covered, write, line_start, width, total, data):
    end = write + len(data)
    if end > line_start + width or end > total:
        raise GraphicsFormatError(f"run of {len(data)} at offset {write} crosses the row edge of width {width}")
    indices[write:end] = data
    covered[write:end] = b"\xff" * len(data)
    return end


def decode_flat(blob, width, height):
    end = IMAGE_DATA_OFFSET + width * height
    if end > len(blob):
        raise GraphicsFormatError(f"flat image needs {end} bytes, blob has {len(blob)}")
    return bytes(blob[IMAGE_DATA_OFFSET:end]), b"\xff" * (width * height), 0, end


def parse_image(blob):
    header = parse_header(blob)
    width = header["width"]
    height = header["height"]
    if header["packed"]:
        indices, covered, skip_count, end = decode_packed(blob, width, height)
    else:
        indices, covered, skip_count, end = decode_flat(blob, width, height)
    tail = blob[end:]
    if len(tail) >= CONTAINER_PAD or any(tail):
        raise GraphicsFormatError(f"{len(tail)} unread bytes follow the image")
    return StillImage(width, height, header["left"], header["top"], header["packed"], indices, covered, skip_count, end)
