import struct

from pipeline.games.rrk import graphics

DESCRIPTOR_VERSION = 0x10001
KIND_ANIMATION = 1
KIND_CURSOR = 11
DESCRIPTOR_PREFIX = struct.Struct("<II")
HEADER_FIELD_COUNT = 16
HEADER_FIELDS = struct.Struct("<16i")
PLACEMENT = struct.Struct("<5i")
EVENT_NUMBERS = struct.Struct("<ii")
SEQUENCE_COUNTS = struct.Struct("<iii")
DESCRIPTOR_FIELDS_START = 8
DEPTH = 8

MODE_ABSOLUTE = 0
MODE_RELATIVE = 1
MODE_ORIGIN_OFFSET = 4
SEQUENCE_MODES = (MODE_ABSOLUTE, MODE_RELATIVE, MODE_ORIGIN_OFFSET)
EVENT_SOUND = 0
EVENT_POST = 1
EVENT_DELAY = 2
EVENT_TYPES = (EVENT_SOUND, EVENT_POST, EVENT_DELAY)
ANCHOR_VALUES = (0, 1, 2, 3, 4)
FLIP_TOGGLE = -1
COMPRESSION_RAW = 0

UNINITIALIZED_DESCRIPTORS = {
    ("Common", 250011): "sequence record is uninitialized memory (0x20 byte name of 0xcd); the cursor has no retail reference",
}

TRAILING_DESCRIPTOR_BYTES = {
    ("Path1B", 4): (3780, "sequence records left behind by the authoring tool; the loader stops after the last counted sequence"),
    ("Path2D", 17): (6, "six zero bytes after the last sequence"),
}


class AnimationFormatError(ValueError):
    pass


class Header:
    def __init__(self, values):
        self.values = tuple(values)
        self.frame_count = values[0]
        self.sequence_count = values[1]
        self.anchor = values[4]
        self.width = values[9]
        self.height = values[10]
        self.depth = values[11]
        self.frame_time = values[12]
        self.loop = values[13]
        self.rewind = values[14]


class Placement:
    def __init__(self, frame_index, position_x, position_y, extra_delay, flip):
        self.frame_index = frame_index
        self.x = position_x
        self.y = position_y
        self.extra_delay = extra_delay
        self.flip = flip


class Event:
    def __init__(self, frame, kind, name, value):
        self.frame = frame
        self.kind = kind
        self.name = name
        self.value = value


class Sequence:
    def __init__(self, name, mode, placements, events):
        self.name = name
        self.mode = mode
        self.placements = placements
        self.events = events


class Descriptor:
    def __init__(self, kind, header, name, alias, sequences):
        self.kind = kind
        self.header = header
        self.name = name
        self.alias = alias
        self.sequences = sequences


class Animation:
    def __init__(self, descriptor, palette, frames):
        self.descriptor = descriptor
        self.palette = palette
        self.frames = frames

    def transparent_index(self):
        key_x, key_y = self.descriptor.header.values[6], self.descriptor.header.values[7]
        first = self.frames[0]
        if not (0 <= key_x < first.width and 0 <= key_y < first.height):
            raise AnimationFormatError(f"transparent key point {key_x},{key_y} is outside the first frame")
        return first.pixels[key_y * first.width + key_x]

    def ignored_placements(self):
        ignored = []
        for sequence in self.descriptor.sequences:
            for position, placement in enumerate(sequence.placements):
                if not 0 <= placement.frame_index < len(self.frames):
                    ignored.append((sequence.name, position, placement.frame_index))
        return ignored


class Reader:
    def __init__(self, data, offset):
        self.data = data
        self.offset = offset

    def take(self, size):
        end = self.offset + size
        if end > len(self.data):
            raise AnimationFormatError("descriptor is cut off")
        chunk = self.data[self.offset : end]
        self.offset = end
        return chunk

    def unpack(self, layout):
        return layout.unpack(self.take(layout.size))

    def string(self):
        length = self.take(1)[0]
        if length == 0xFF:
            (length,) = struct.unpack("<H", self.take(2))
            if length == 0xFFFF:
                (length,) = struct.unpack("<I", self.take(4))
        return self.take(length).decode("latin-1")


def read_sequence(reader):
    name = reader.string()
    frame_count, event_count, mode = reader.unpack(SEQUENCE_COUNTS)
    if frame_count < 0 or event_count < 0:
        raise AnimationFormatError(f"sequence {name} has a negative count")
    if mode not in SEQUENCE_MODES:
        raise AnimationFormatError(f"sequence {name} has mode {mode}")
    placements = [Placement(*reader.unpack(PLACEMENT)) for _ in range(frame_count)]
    events = []
    for _ in range(event_count):
        frame, kind = reader.unpack(EVENT_NUMBERS)
        event_name = reader.string()
        (value,) = struct.unpack("<i", reader.take(4))
        events.append(Event(frame, kind, event_name, value))
    return Sequence(name, mode, placements, events)


def parse_descriptor(descriptor, expected_kind, uninitialized=False, trailing=0):
    if descriptor is None:
        raise AnimationFormatError("resource has no descriptor")
    if len(descriptor) < DESCRIPTOR_FIELDS_START + HEADER_FIELDS.size:
        raise AnimationFormatError("descriptor is shorter than its header")
    version, kind = DESCRIPTOR_PREFIX.unpack_from(descriptor, 0)
    if version != DESCRIPTOR_VERSION or kind != expected_kind:
        raise AnimationFormatError(f"descriptor version {version:#x} kind {kind} is not kind {expected_kind}")
    reader = Reader(descriptor, DESCRIPTOR_FIELDS_START)
    header = Header(reader.unpack(HEADER_FIELDS))
    if header.depth != DEPTH:
        raise AnimationFormatError(f"descriptor depth {header.depth} is not {DEPTH}")
    if header.anchor not in ANCHOR_VALUES:
        raise AnimationFormatError(f"descriptor anchor {header.anchor} is unknown")
    if header.loop not in (0, 1) or header.rewind not in (0, 1):
        raise AnimationFormatError("descriptor loop or rewind flag is not 0 or 1")
    name = reader.string()
    alias = reader.string()
    sequences = []
    if uninitialized:
        return Descriptor(kind, header, name, alias, sequences)
    for _ in range(header.sequence_count):
        sequences.append(read_sequence(reader))
    if len(descriptor) - reader.offset != trailing:
        raise AnimationFormatError(f"descriptor has {len(descriptor) - reader.offset} bytes after its last sequence, not {trailing}")
    return Descriptor(kind, header, name, alias, sequences)


def decode_frame_rle8(data, width, height):
    stride = (width + 3) & ~3
    pixels = bytearray(stride * height)
    cursor = 0
    row = 0
    column = 0
    total = len(data)
    while True:
        if cursor + 2 > total:
            raise AnimationFormatError("RLE data ends before the end-of-bitmap code")
        count = data[cursor]
        value = data[cursor + 1]
        cursor += 2
        if count:
            if row >= height or column + count > stride:
                raise AnimationFormatError("RLE run leaves the frame")
            start = row * stride + column
            pixels[start : start + count] = bytes([value]) * count
            column += count
        elif value == 0:
            row += 1
            column = 0
        elif value == 1:
            if cursor != total:
                raise AnimationFormatError("RLE data continues after the end-of-bitmap code")
            return bytes(pixels), stride
        elif value == 2:
            raise AnimationFormatError("RLE delta codes are not allowed")
        else:
            padded = value + (value & 1)
            if cursor + padded > total:
                raise AnimationFormatError("RLE literal run is cut off")
            if row >= height or column + value > stride:
                raise AnimationFormatError("RLE literal run leaves the frame")
            start = row * stride + column
            pixels[start : start + value] = data[cursor : cursor + value]
            cursor += padded
            column += value


class Frame:
    def __init__(self, width, height, compression, pixels):
        self.width = width
        self.height = height
        self.compression = compression
        self.pixels = pixels


def crop_rows(padded, stride, width, height):
    return b"".join(padded[row * stride : row * stride + width] for row in range(height))


def parse_taf(blob):
    try:
        frame_count, palette = graphics.parse_header_prefix(blob)
    except graphics.GraphicsFormatError as error:
        raise AnimationFormatError(str(error)) from error
    cursor = graphics.HEADER_SIZE + graphics.PALETTE_BYTES
    frames = []
    for _ in range(frame_count):
        if cursor + graphics.FRAME_HEADER_SIZE > len(blob):
            raise AnimationFormatError("frame header is cut off")
        planes, width, height, size, compression = graphics.FRAME_HEADER.unpack_from(blob, cursor)
        cursor += graphics.FRAME_HEADER_SIZE
        if planes != 1:
            raise AnimationFormatError(f"frame planes {planes} is not 1")
        if compression not in (COMPRESSION_RAW, graphics.COMPRESSION_RLE8):
            raise AnimationFormatError(f"frame compression {compression} is not raw or RLE8")
        if width <= 0 or height <= 0:
            raise AnimationFormatError(f"frame size {width}x{height} is not positive")
        if cursor + size > len(blob):
            raise AnimationFormatError("frame data is cut off")
        stride = (width + 3) & ~3
        if compression == COMPRESSION_RAW:
            if size != stride * height:
                raise AnimationFormatError("raw frame size is not stride times height")
            padded = blob[cursor : cursor + size]
        else:
            padded, stride = decode_frame_rle8(blob[cursor : cursor + size], width, height)
        cursor += size
        frames.append(Frame(width, height, compression, crop_rows(padded, stride, width, height)))
    if cursor != len(blob):
        raise AnimationFormatError(f"{len(blob) - cursor} bytes follow the last frame")
    return palette, frames


def check_sequences(descriptor):
    for sequence in descriptor.sequences:
        for placement in sequence.placements:
            if placement.flip not in (0, FLIP_TOGGLE):
                raise AnimationFormatError(f"sequence {sequence.name} has flip value {placement.flip}")
        for event in sequence.events:
            if event.kind not in EVENT_TYPES:
                raise AnimationFormatError(f"sequence {sequence.name} has event type {event.kind}")


def parse(blob, descriptor, kind, uninitialized=False, trailing=0):
    parsed = parse_descriptor(descriptor, kind, uninitialized, trailing)
    palette, frames = parse_taf(blob)
    if len(frames) != parsed.header.frame_count:
        raise AnimationFormatError(f"descriptor says {parsed.header.frame_count} frames, the stream holds {len(frames)}")
    check_sequences(parsed)
    return Animation(parsed, palette, frames)


def decode_all(loaded):
    decoded = {}
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            if kind not in ("ANI", "CUR"):
                continue
            descriptor_kind = KIND_ANIMATION if kind == "ANI" else KIND_CURSOR
            uninitialized = (library_name, resource_id) in UNINITIALIZED_DESCRIPTORS
            trailing = TRAILING_DESCRIPTOR_BYTES.get((library_name, resource_id), (0, ""))[0]
            animation = parse(entry["payload"], entry["descriptor"], descriptor_kind, uninitialized, trailing)
            decoded[f"{kind}:{library_name}:{resource_id}"] = animation
    return decoded
