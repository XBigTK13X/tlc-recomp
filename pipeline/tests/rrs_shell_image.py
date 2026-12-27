import struct

from pipeline.games.rrs import (
    board_tables,
    data_tables,
    entrance_tables,
    mirror_tables,
    shell_tables,
    skillway_tables,
    table_readers,
)
from pipeline.tests import rrs_email_image, rrs_journal_image, rrs_runway_image, rrs_science_image
from pipeline.tests.test_rrs_compositions import composition_blob
from pipeline.tests.test_rrs_sequences import SMALL_CEL, sequence_blob
from pipeline.tests.test_rrs_texts import text_blob
from pipeline.tlc.pe_image import PeImage

IMAGE_BASE = 0x00400000
SECTIONS = ((b"CODE", 0x1000, 0x7F000), (b"DATA", 0x80000, 0x20000))
PE_OFFSET = 0x40
OPTIONAL_HEADER_SIZE = 96
FIRST_RAW_POINTER = 0x400
HEAP_VA = 0x00490000
SKILLWAY_HEAP_VA = 0x00498000
MIRROR_HEAP_VA = 0x0049C000
SCIENCE_HEAP_VA = 0x0049E000
JOURNAL_HEAP_VA = 0x0049F000
EMAIL_HEAP_VA = 0x0049F800
RESOURCE_NUMBERS = range(1, 30000)
FIRST_SLIDE = 700
OPTIONS_BOARD = 800
FIRST_CONTROL = 1900
REMOVE_NAME_DIALOG = 41
LIST_FULL_DIALOG = 42
PLAY_ORDER = (6, 9, 16, -3, 7, 9, 11, 18, 3, 6)
MOVIE_NAMES = ("tuneone.smk", "tunetwo.smk", "LOGO.SMK", "TITLE.SMK", "START.SMK", "END.SMK")
RANK_LINES = ("10 aa", "20 bb", "30 cc", "40 dd", "50 ee", "60 ff", ">gg", ">%ld of %ld", ">hh", ">jj")
WORLD_DOORS = (
    (0, 1, 1, 0, 0),
    (1, 0, 4, 0, 0),
    (0, 0, 0, 0, -1),
    (10, 5, 5, 4, 4),
    (11, 4, 6, 4, 4),
    (0, 0, 0, 0, -2),
    (20, 9, 7, 8, 8),
    (21, 8, 8, 8, 8),
    (0, 0, 0, 0, -3),
)
SKILLWAY_START = 30001
SKILLWAY_PICTURE_COUNT = 2
SKILLWAY_TILE_COUNT = 8
SKILLWAY_TILE_SHEETS = (2500, 2501)
SKILLWAY_FLAGS = (0x00, 0x01, 0xC1)
MIRROR_COMPOSITION = 2600
MIRROR_TEXT = 2610
MIRROR_DEMO = 2620
MIRROR_DEMO_PICTURES = 3
MIRROR_LEFT_COUNT = 2
MIRROR_RIGHT_COUNT = 4
MIRROR_HALL_MUSIC = 2630
ROOM_SPEECH_FILES = ("tower", "jpicspch", "emspch", "scspch")
SITE_VALUES = {
    shell_tables.SIGN_IN_WELCOME_COUNT: 2,
    shell_tables.REMOVE_NAME_DIALOG: REMOVE_NAME_DIALOG,
    shell_tables.LIST_FULL_DIALOG: LIST_FULL_DIALOG,
    shell_tables.CLOSING_MOVIE: 5,
    shell_tables.TRANSITION_PROGRESS_COUNT: 2,
    shell_tables.TRANSITION_FIRST_SONG_OFFSET: -13,
    entrance_tables.WORLD_DOOR_BOUNDS["first_part_end"]: 4,
    entrance_tables.WORLD_DOOR_BOUNDS["second_part_start"]: 4,
    entrance_tables.WORLD_DOOR_BOUNDS["second_part_end"]: 8,
    entrance_tables.WORLD_DOOR_BOUNDS["third_part_start"]: 8,
    entrance_tables.ROOM_BUSY_COUNT: 3,
    entrance_tables.RUNWAY_PLACE_COUNT: 3,
    entrance_tables.RUNWAY_LATE_FROM: 4,
    board_tables.PROGRESS_LOW_SCORE_CHOICE: 3,
    board_tables.OPTIONS_COMPOSITION: OPTIONS_BOARD,
    board_tables.OPTIONS_FIRST_CONTROL: -FIRST_CONTROL,
    board_tables.OPTIONS_LAST_CONTROL: len(board_tables.OPTIONS_ACTIONS),
    board_tables.OPTIONS_FIRST_SLIDE: FIRST_SLIDE,
    **dict.fromkeys(skillway_tables.HURT_COUNTS, 8),
    mirror_tables.HALL_CHOICES["praise"][1]: 3,
    mirror_tables.HALL_CHOICES["door_lines"][1]: 2,
    mirror_tables.HALL_CHOICES["sam_lines"][1]: 1,
    mirror_tables.HALL_MUSIC: MIRROR_HALL_MUSIC,
    **rrs_runway_image.SITE_VALUES,
    **rrs_science_image.SITE_VALUES,
    **rrs_journal_image.SITE_VALUES,
    **rrs_email_image.SITE_VALUES,
}


def is_site(value):
    return isinstance(value, tuple) and len(value) == 3 and isinstance(value[1], bytes)


def sites_in(value):
    if is_site(value):
        yield value
    elif isinstance(value, (tuple, list)):
        for item in value:
            yield from sites_in(item)
    elif isinstance(value, dict):
        yield from sites_in(list(value.values()))


def words(*values):
    return struct.pack(f"<{len(values)}h", *values)


def longs(*values):
    return struct.pack(f"<{len(values)}i", *values)


def make_image(writes):
    data = bytearray(FIRST_RAW_POINTER + sum(size for _, _, size in SECTIONS))
    data[0:2] = b"MZ"
    struct.pack_into("<I", data, 0x3C, PE_OFFSET)
    data[PE_OFFSET : PE_OFFSET + 4] = b"PE\x00\x00"
    struct.pack_into("<H", data, PE_OFFSET + 6, len(SECTIONS))
    struct.pack_into("<H", data, PE_OFFSET + 20, OPTIONAL_HEADER_SIZE)
    struct.pack_into("<I", data, PE_OFFSET + 24 + 28, IMAGE_BASE)
    raw_pointer = FIRST_RAW_POINTER
    for index, (name, address, size) in enumerate(SECTIONS):
        entry = PE_OFFSET + 24 + OPTIONAL_HEADER_SIZE + index * 40
        data[entry : entry + 8] = name.ljust(8, b"\x00")
        struct.pack_into("<IIII", data, entry + 8, size, address, size, raw_pointer)
        raw_pointer += size
    image = PeImage(bytes(data))
    for address, payload in writes.items():
        offset = image.file_offset(address, len(payload))
        data[offset : offset + len(payload)] = payload
    return PeImage(bytes(data))


def site_writes():
    writes = {}
    for module in data_tables.ACTIVITY_MODULES:
        for site in sites_in([value for name, value in vars(module).items() if name.isupper()]):
            address, opcode, width = site
            default = 9 if width == 1 else 1000 + len(writes)
            value = SITE_VALUES.get(site, default)
            writes[address] = opcode + struct.pack(table_readers.IMMEDIATE_FORMATS[width], value)
    for left_address, width_address, _ in board_tables.PROGRESS_LINES.values():
        writes[left_address] = b"\x68" + longs(400)
        writes[width_address] = b"\x68" + longs(200)
    return writes


class Heap:
    def __init__(self, address=HEAP_VA):
        self.address = address
        self.writes = {}

    def add(self, payload):
        address = self.address
        self.writes[address] = payload
        self.address += len(payload) + -len(payload) % 4
        return address


def speech_writes():
    entrance = entrance_tables
    board = board_tables
    heap = Heap()

    def script(*cues):
        return heap.add(words(*cues, 11, -8, 12, 0))

    sam = script(-110)
    listed = heap.add(longs(sam, sam, 0))
    counted = heap.add(longs(2, sam, sam))
    choices = heap.add(words(2, 13, 14))
    plain = heap.add(words(15, 16, 0))
    writes = {
        entrance.WORLD_FIRST_VISIT_VA: words(-110, 11, 0),
        entrance.WORLD_VISITOR_ARRIVES_VA: words(-120, 11, -122, 0),
        entrance.WORLD_SAM_LINES_VA: longs(sam, sam, 0),
        entrance.WORLD_VISITOR_LINES_VA: longs(sam, 0),
        entrance.WORLD_NOT_STARTED_BY_SPACE_VA: words(21, 22, 0),
        entrance.ROOM_INTRODUCTIONS_VA: longs(*[script(-130)] * entrance.ACTIVITY_COUNT),
        entrance.ROOM_SAM_AFTER_COUNT_VA: longs(1, sam),
        entrance.ROOM_REWARD_VA: words(-110, 11, 0),
        entrance.ROOM_REWARD_CLICKED_VA: longs(1, sam),
        entrance.RUNWAY_GREETINGS_VA: longs(*[script(-101, number) for number in range(31, 37)]),
        entrance.RUNWAY_INSTRUCTIONS_VA: longs(*[script(-102, number) for number in range(41, 53)]),
        entrance.RUNWAY_REMINDERS_VA: longs(*[listed] * 12),
        entrance.RUNWAY_OBJECT_LINES_VA: longs(*[sam] * entrance.RUNWAY_OBJECT_COUNT),
        board.PROGRESS_FIRST_VISIT_VA: words(15, 16, 0),
        board.PROGRESS_NEW_RANK_VA: longs(*[plain] * board.RANK_COUNT),
        board.PROGRESS_NEW_STAGE_VA: longs(*[plain] * board.RANK_COUNT),
        board.BEZEL_NO_ACTIVITIES_VA: words(2, 13, 14),
        board.BEZEL_ABOUT_ACTIVITIES_VA: words(1, 13),
        board.BEZEL_ABOUT_STAGES_VA: words(1, 13),
        board.BEZEL_ACTIVITY_COUNTS_VA: longs(*[choices] * board.BEZEL_COUNT_LISTS),
        board.BEZEL_STAGE_COUNTS_VA: longs(*[choices] * board.BEZEL_COUNT_LISTS),
        board.OPTIONS_GREETING_VA: words(3, 13, 14, 15),
    }
    writes.update({address: longs(*[counted] * entrance.ACTIVITY_COUNT) for address in entrance.ROOM_CHOICES_VAS.values()})
    hosts = zip(entrance.SKILLWAY_INTRODUCTION_VAS, entrance.SKILLWAY_REMINDER_VAS, (-120, -115), strict=True)
    for introduction_address, reminder_address, cue in hosts:
        writes[introduction_address] = longs(*[script(cue)] * entrance.SKILLWAY_ROOM_COUNT)
        writes[reminder_address] = longs(*[listed] * entrance.SKILLWAY_ROOM_COUNT)
    names = {name: heap.add(name.encode("ascii") + b"\0") for name in ROOM_SPEECH_FILES}
    rows = []
    for index in range(entrance.ROOM_COUNT):
        activity = index - entrance.TOWER_ROOM_COUNT
        speech = "tower" if activity < 0 else "scspch" if activity % 2 == 0 else ("jpicspch", "emspch")[activity // 2 % 2]
        rows.append(longs(names["tower"]) + words(100 + index, 300, 1, 200 + index) + longs(names[speech]))
    writes[entrance.ROOM_TABLE_VA] = b"".join(rows)
    movies = [heap.add(name.encode("ascii") + b"\0") for name in MOVIE_NAMES]
    writes[shell_tables.MOVIE_NAME_TABLE_VA] = longs(*movies)
    return {**writes, **heap.writes}


def skillway_writes():
    tables = skillway_tables
    heap = Heap(SKILLWAY_HEAP_VA)
    places = [
        words(room, SKILLWAY_START, SKILLWAY_FLAGS[index % len(SKILLWAY_FLAGS)], 200 + index)
        for index, room in enumerate(reversed(range(tables.ROOM_COUNT)))
    ]
    room = longs(3, SKILLWAY_PICTURE_COUNT, SKILLWAY_TILE_COUNT, *reversed(SKILLWAY_TILE_SHEETS))
    first_lines = heap.add(words(3, 11, 13, 14))
    second_lines = heap.add(words(4, 15, 13, 14, 16))
    writes = {
        tables.PLACE_TABLE_VA: b"".join(places),
        tables.ROOM_TABLE_VA: room * tables.ROOM_COUNT,
        tables.HOW_TO_LINES_VA: words(11, *range(31, 42)),
        tables.PRAISE_LINES_VA: words(5, 51, 52, 53, 54, 0),
        tables.HURT_SOUNDS_VA: words(*range(61, 69)),
    }
    for address, lines in zip(tables.RULE_LINE_VAS, (first_lines, second_lines), strict=True):
        writes[address] = longs(*[lines] * tables.ROOM_COUNT)
    return {**writes, **heap.writes}


def add_skillway_resources(resources):
    def picture(*regions):
        return composition_blob([(-region, 0, 0, 5, 5, ()) for region in regions])

    for room in range(skillway_tables.ROOM_COUNT):
        name = skillway_tables.room_file(room)
        resources["COMB"][f"{name}:{SKILLWAY_START}"] = picture(1, 100, 203, 302, 401)
        resources["COMB"][f"{name}:{SKILLWAY_START + 1}"] = picture(47, 104, 205, 306, 407)
    for sheet in SKILLWAY_TILE_SHEETS:
        resources["ASEQ"][f"BEZEL:{sheet}"] = tile_sheet(skillway_tables.TILES_PER_SHEET)


def tile_sheet(tile_count):
    return sequence_blob([(0, 0, -4, 0), *[(0, 0, 0, 0)] * tile_count, (0, 0, -2, 0), (0, 0, -1, 0)])


def mirror_writes():
    tables = mirror_tables
    heap = Heap(MIRROR_HEAP_VA)

    def script(*codes):
        return heap.add(words(*codes, 0))

    def per_level(pointer):
        return longs(*[pointer] * tables.LEVEL_COUNT, 0)

    demonstration = script(-130, -140, 71, -141, -142, 72, -141, -142, 73, -144, 74, -110, 75)
    short = script(-130, 76)
    openings = [demonstration if level == 0 else short for level in range(tables.LEVEL_COUNT)]
    level = longs(MIRROR_COMPOSITION, MIRROR_LEFT_COUNT, MIRROR_RIGHT_COUNT, MIRROR_TEXT)
    visitor = script(-130, 11, 12)
    writes = {
        tables.LEVEL_TABLE_VA: level * tables.LEVEL_COUNT,
        tables.LEVEL_MUSIC_VA: words(*range(200, 200 + tables.LEVEL_COUNT)),
        tables.OPENING_LINES_VA: longs(*openings),
        tables.RETURNING_LINES_VA: longs(*[short] * tables.LEVEL_COUNT),
        tables.IDLE_LINES_VA: per_level(heap.add(longs(short, script(-130, 77, 78), 0))),
        tables.EXPLANATION_WAITS_VA: per_level(script(-130, 79)),
        tables.HALL_INTRODUCTIONS_VA: longs(*[visitor] * tables.LEVEL_COUNT),
        tables.HALL_REMINDERS_VA: longs(visitor, visitor, 0),
        tables.HALL_CHOICES["praise"][0]: longs(*[script(-130, 11, -122)] * 3),
        tables.HALL_CHOICES["door_lines"][0]: longs(visitor, visitor),
        tables.HALL_CHOICES["sam_lines"][0]: longs(script(-110, 11)),
    }
    for addresses, cue in zip(tables.EXPLANATION_VAS.values(), (-146, -147), strict=True):
        writes[addresses["first"]] = per_level(script(-110, 81, cue, 82))
        writes[addresses["later"]] = per_level(script(-110, cue, 82))
    return {**writes, **heap.writes}


def mirror_text(section_count):
    lines = []
    for section in range(1, section_count + 1):
        lines += [f"&{section},0", "&T,0,0,90,90,0,30,l", "aa"]
    return text_blob(*lines, "&")


def add_mirror_resources(resources):
    rows = [(MIRROR_DEMO + index - mirror_tables.DEMO_PICTURE_ROW, 0, 0, 5, 5, ()) for index in range(6)]
    resources["COMB"][f"BEZEL:{MIRROR_COMPOSITION}"] = composition_blob(rows)
    resources["TEXT"][f"BEZEL:{MIRROR_TEXT}"] = mirror_text(MIRROR_LEFT_COUNT + MIRROR_RIGHT_COUNT)
    resources["ASEQ"][f"BEZEL:{MIRROR_DEMO}"] = demonstration_sheet(MIRROR_DEMO_PICTURES)


def demonstration_sheet(picture_count):
    events = [(index, 0, 0, 0) for index in range(picture_count)]
    return sequence_blob([(0, 0, -4, 0), *events, (0, 0, -1, 0)], cels=[SMALL_CEL] * picture_count)


def table_writes():
    actions = list(board_tables.OPTIONS_ACTIONS)
    addresses = [board_tables.OPTIONS_NO_ACTION_VA, *actions]
    addresses += [board_tables.OPTIONS_NO_ACTION_VA] * (board_tables.OPTIONS_CASE_COUNT - len(addresses))
    return {
        shell_tables.SIGN_IN_WELCOME_VA: words(17, 18),
        shell_tables.PLAY_ORDER_VA: longs(*PLAY_ORDER, 0),
        shell_tables.MOVIE_COUNTER_VA: words(2),
        shell_tables.TRANSITION_PROGRESS_VA: words(17, 18),
        entrance_tables.WORLD_DOOR_VA: b"".join(words(*row) for row in WORLD_DOORS),
        entrance_tables.SKILLWAY_ORDER_VA: words(*reversed(range(entrance_tables.SKILLWAY_ROOM_COUNT))),
        board_tables.OPTIONS_CONTROL_CASES_VA: bytes([0, *range(1, len(actions) + 1)]),
        board_tables.OPTIONS_CASE_ADDRESSES_VA: longs(*addresses),
    }


def all_writes():
    science = rrs_science_image.science_writes(Heap(SCIENCE_HEAP_VA))
    journal = rrs_journal_image.journal_writes(Heap(JOURNAL_HEAP_VA))
    email = rrs_email_image.email_writes(Heap(EMAIL_HEAP_VA))
    activities = {**skillway_writes(), **mirror_writes(), **rrs_runway_image.runway_writes(), **science, **journal}
    return {**site_writes(), **speech_writes(), **activities, **email, **table_writes()}


def make_loaded():
    resources = {
        type_name: {f"BEZEL:{number}": b"" for number in RESOURCE_NUMBERS} for type_name in ("ASEQ", "COMB", "TEXT", "WAVE")
    }
    resources["LIPS"] = {"BEZEL:11": b""}
    bezel_rows = []
    for index, (_, count) in enumerate(board_tables.BEZEL_CONTROLS):
        bezel_rows += [(1000 + index, 0, 0, 5, 5, ())] * count
    resources["COMB"][f"BEZEL:{board_tables.BEZEL_COMPOSITION}"] = composition_blob(bezel_rows)
    controls = range(FIRST_CONTROL + 1, FIRST_CONTROL + 1 + len(board_tables.OPTIONS_ACTIONS))
    resources["COMB"][f"BEZEL:{OPTIONS_BOARD}"] = composition_blob([(number, 0, 0, 5, 5, ()) for number in controls])
    resources["TEXT"][board_tables.RANKS_TEXT] = text_blob(*RANK_LINES)
    picture = sequence_blob([(0, 0, 0, 0), (0, 0, -1, 0)])
    for number in (FIRST_SLIDE, FIRST_SLIDE + 1):
        resources["ASEQ"][f"BEZEL:{number}"] = picture
    resources["ASEQ"][f"BEZEL:{FIRST_SLIDE + 2}"] = sequence_blob([(0, 0, -4, 0), (0, 0, 0, 0), (0, 0, -1, 0)])
    add_skillway_resources(resources)
    add_mirror_resources(resources)
    rrs_runway_image.add_runway_resources(resources)
    rrs_science_image.add_science_resources(resources)
    rrs_journal_image.add_journal_resources(resources)
    rrs_email_image.add_email_resources(resources)
    movies = {name.partition(".")[0].lower(): b"" for name in MOVIE_NAMES}
    return {"resources": resources, "movies": movies}


def dialog_data(title, items, font=True):
    def name(text):
        return text.encode("utf-16-le") + b"\0\0"

    data = struct.pack("<IIH4h", 0x40 if font else 0, 0, len(items), 0, 0, 100, 50) + b"\0\0" * 2 + name(title)
    if font:
        data += struct.pack("<H", 8) + name("Face")
    for number, text in items:
        data += bytes(-len(data) % 4)
        data += struct.pack("<II4hH", 0, 0, 0, 0, 10, 10, number) + b"\xff\xff\x80\0" + name(text) + b"\0\0"
    return data
