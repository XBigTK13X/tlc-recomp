import dataclasses
import struct

from pipeline.games.rrf import pictures

ANIMATION_MAGIC = b"ANG\0"
ANIMATION_HEADER = struct.Struct("<4s6I")
ANIMATION_VERSION = (0, 1)
SOUND_MAGIC = b"KWAV"
SOUND_HEADER = struct.Struct("<4sI")
RUNTIME_DWORDS = 5
SPRITE_LIMIT = 32
LOOP_SLOT_LIMIT = 4
FRAME_MILLISECONDS = 100

OP_END = 0x7F00
OP_FRAME_END = 0x7F01
OP_PLACE = 0x7F02
OP_SOUND = 0x7F03
OP_LOOP = 0x7F04
WORD_SIZE = 2
OPERANDS = {
    OP_END: struct.Struct("<"),
    OP_FRAME_END: struct.Struct("<"),
    OP_PLACE: struct.Struct("<4h"),
    OP_SOUND: struct.Struct("<2h"),
    OP_LOOP: struct.Struct("<3h"),
}

CHARACTER_MAGIC = b"CHR\0"
POSE_MAGIC = b"ACTN"
PART_MAGIC = b"PART"
CHUNK_HEADER = struct.Struct("<4sII")
NAME_SIZE = 64
CHARACTER_RESERVED_SIZE = 256
POSE_RESERVED_SIZE = 256
PART_RUNTIME_SIZE = 252
DWORD = struct.Struct("<I")

EYES_PREFIX = "Eyes"
TALKER_PREFIX = "Talker"
EYES_REST_FRAME = 1
EYES_BLINK_FRAME = 0
TALKER_FULL_FRAME_COUNT = 10
TALKER_REST_FRAME = 9


class AnimationError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class Placement:
    x: int
    y: int
    cel: int


@dataclasses.dataclass(frozen=True)
class Loop:
    target_frame: int
    slot: int
    count: int

    def is_endless(self):
        return self.count == 0


@dataclasses.dataclass(frozen=True)
class Frame:
    placements: tuple
    sounds: tuple
    loop: Loop | None


@dataclasses.dataclass(frozen=True)
class Animation:
    cels: tuple
    sounds: tuple
    sprite_count: int
    frames: tuple

    def still(self, frame_index):
        if not 0 <= frame_index < len(self.frames):
            return None
        placements = self.frames[frame_index].placements
        return placements[0] if placements else None


@dataclasses.dataclass(frozen=True)
class Part:
    name: str
    layer: int

    def is_eyes(self):
        return self.name.startswith(EYES_PREFIX)

    def is_talker(self):
        return self.name.startswith(TALKER_PREFIX)

    def rest_frame(self, animation):
        if self.is_eyes():
            return EYES_REST_FRAME if len(animation.frames) > 1 else None
        if self.is_talker() and len(animation.frames) == TALKER_FULL_FRAME_COUNT:
            return TALKER_REST_FRAME
        return 0


@dataclasses.dataclass(frozen=True)
class Pose:
    name: str
    animations: tuple


@dataclasses.dataclass(frozen=True)
class Character:
    parts: tuple
    poses: tuple

    def draw_order(self):
        return sorted(range(len(self.parts)), key=lambda part_index: self.parts[part_index].layer)

    def rest_placements(self, pose_index):
        placements = []
        for part_index in self.draw_order():
            animation = self.poses[pose_index].animations[part_index]
            if animation is None:
                continue
            frame_index = self.parts[part_index].rest_frame(animation)
            placement = None if frame_index is None else animation.still(frame_index)
            if placement is not None:
                placements.append((part_index, placement))
        return placements


class Reader:
    def __init__(self, payload, start, end):
        self.payload = payload
        self.cursor = start
        self.end = end

    def take(self, size, label):
        start = self.cursor
        if start + size > self.end:
            raise AnimationError(f"{label} is cut off")
        self.cursor = start + size
        return self.payload[start : self.cursor]

    def unpack(self, layout, label):
        return layout.unpack(self.take(layout.size, label))

    def number(self, label):
        return self.unpack(DWORD, label)[0]

    def zeros(self, size, label):
        if any(self.take(size, label)):
            raise AnimationError(f"{label} is not zero")

    def name(self, label):
        name, terminator, _ = self.take(NAME_SIZE, label).partition(b"\0")
        if not name or not terminator:
            raise AnimationError(f"{label} is empty or has no end")
        return name.decode("latin-1")

    def chunk(self, magic, label):
        found, reserved, size = self.unpack(CHUNK_HEADER, label)
        if found != magic or reserved:
            raise AnimationError(f"{label} starts with {found!r}, {reserved}")
        end = self.cursor + size
        if end > self.end:
            raise AnimationError(f"{label} is cut off")
        return Reader(self.payload, self.cursor, end)

    def finish(self, label):
        if self.cursor != self.end:
            raise AnimationError(f"{label} has {self.end - self.cursor} bytes left")


def read_script(reader, cel_count, sound_count, sprite_count):
    script_start = reader.cursor
    frame_starts = {0: 0}
    frames = []
    placements, sounds, loop = [], [], None
    word = struct.Struct("<H")
    while True:
        (operation,) = reader.unpack(word, "script")
        if operation not in OPERANDS:
            raise AnimationError(f"script operation {operation:#x} is unknown")
        operands = reader.unpack(OPERANDS[operation], "script")
        if operation == OP_END:
            if placements or sounds or loop:
                raise AnimationError("script ends inside a frame")
            return tuple(frames)
        if operation == OP_FRAME_END:
            frames.append(Frame(tuple(placements), tuple(sounds), loop))
            placements, sounds, loop = [], [], None
            frame_starts[(reader.cursor - script_start) // WORD_SIZE] = len(frames)
        elif operation == OP_PLACE:
            x_position, y_position, cel, reserved = operands
            if not 0 <= cel < cel_count or reserved:
                raise AnimationError(f"placement of cel {cel}, {reserved} with {cel_count} cels")
            placements.append(Placement(x_position, y_position, cel))
            if len(placements) > sprite_count:
                raise AnimationError(f"frame {len(frames)} needs more than {sprite_count} sprites")
        elif operation == OP_SOUND:
            sound, reserved = operands
            if not cel_count <= sound < cel_count + sound_count or reserved:
                raise AnimationError(f"cue of sound {sound}, {reserved} is out of range")
            sounds.append(sound - cel_count)
        else:
            target, slot, count = operands
            if placements or sounds or loop:
                raise AnimationError("loop is not at the start of a frame")
            if target not in frame_starts or frame_starts[target] == len(frames):
                raise AnimationError(f"loop target {target} is not the start of an earlier frame")
            if not 0 <= slot < LOOP_SLOT_LIMIT or count < 0:
                raise AnimationError(f"loop slot {slot} with count {count} is not valid")
            loop = Loop(frame_starts[target], slot, count)


def read_sound(reader):
    start = reader.cursor
    magic, sample_count = reader.unpack(SOUND_HEADER, "sound")
    if magic != SOUND_MAGIC:
        raise AnimationError(f"sound starts with {magic!r}")
    reader.take(sample_count, "sound")
    return reader.payload[start : reader.cursor]


def read_picture(reader):
    try:
        picture = pictures.read_at(reader.payload, reader.cursor)
    except pictures.PictureError as error:
        raise AnimationError(str(error)) from error
    reader.take(picture.size, "cel")
    return picture


def read_animation(payload, start, end):
    reader = Reader(payload, start, end)
    header = reader.unpack(ANIMATION_HEADER, "animation header")
    magic, *version, cel_count, sound_count, sprite_count, script_offset = header
    if magic != ANIMATION_MAGIC or tuple(version) != ANIMATION_VERSION:
        raise AnimationError(f"animation starts with {magic!r}, {version}")
    if not 1 <= sprite_count <= SPRITE_LIMIT:
        raise AnimationError(f"animation uses {sprite_count} sprites")
    payload_count = cel_count + sound_count
    offset_size = DWORD.size * (payload_count + 1)
    offsets = [offset for (offset,) in DWORD.iter_unpack(reader.take(offset_size, "offset table"))]
    if offsets[-1] != end - start:
        raise AnimationError(f"animation declares {offsets[-1]} bytes, has {end - start}")
    reader.zeros(DWORD.size * (payload_count + RUNTIME_DWORDS), "runtime table")
    if reader.cursor != start + script_offset:
        raise AnimationError(f"script offset {script_offset} is not {reader.cursor - start}")
    frames = read_script(reader, cel_count, sound_count, sprite_count)
    items = []
    for index, offset in enumerate(offsets[:-1]):
        if start + offset != reader.cursor:
            raise AnimationError(f"item {index} starts at {offset}, the data is at {reader.cursor - start}")
        items.append(read_picture(reader) if index < cel_count else read_sound(reader))
    reader.finish("animation")
    return Animation(tuple(items[:cel_count]), tuple(items[cel_count:]), sprite_count, frames)


def decode_animation(payload):
    return read_animation(payload, 0, len(payload))


def frame_count(payload):
    return len(decode_animation(payload).frames)


def read_part(reader):
    name = reader.name("part name")
    reader.zeros(PART_RUNTIME_SIZE, "part runtime data")
    return Part(name, reader.number("part layer"))


def read_pose_animation(reader):
    part = reader.chunk(PART_MAGIC, "pose part")
    reader.cursor = part.end
    part.name("pose part name")
    part.name("pose part source name")
    size = part.number("pose part size")
    if size != part.end - part.cursor:
        raise AnimationError(f"pose part declares {size} bytes, has {part.end - part.cursor}")
    return read_animation(part.payload, part.cursor, part.end) if size else None


def read_pose(reader, part_count):
    pose = reader.chunk(POSE_MAGIC, "pose")
    reader.cursor = pose.end
    pose.zeros(POSE_RESERVED_SIZE, "pose reserved data")
    name = pose.name("pose name")
    animations = tuple(read_pose_animation(pose) for _ in range(part_count))
    pose.finish("pose")
    return Pose(name, animations)


def decode_character(payload):
    whole = Reader(payload, 0, len(payload))
    reader = whole.chunk(CHARACTER_MAGIC, "character")
    whole.cursor = reader.end
    whole.finish("character")
    reader.zeros(CHARACTER_RESERVED_SIZE, "character reserved data")
    parts = tuple(read_part(reader) for _ in range(reader.number("part count")))
    poses = tuple(read_pose(reader, len(parts)) for _ in range(reader.number("pose count")))
    reader.finish("character")
    return Character(parts, poses)
