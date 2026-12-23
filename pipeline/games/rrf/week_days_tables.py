import itertools

from pipeline.games.rrf import clip_tables, entries, sounds, table_readers
from pipeline.games.rrf.table_readers import ADD_EAX, COMPARE_EBX, PUSH_BYTE, DataTableError

TURTLE = "turtle"
RABBIT = "rabbit"
SINGER = "singer"
SPEAKERS = {0x00442560: TURTLE, 0x00442564: RABBIT, 0x0044255C: SINGER}
DAY_COUNT = 7
ROW_COUNT = 4
SPOT_COUNT = 3
NO_DAY = -1
COMPARE_EDX = (bytes.fromhex("83fa"), 1)
SUBTRACT_EDX = (bytes.fromhex("83ea"), 1)
LOAD_POINT = (bytes.fromhex("8b14c5"), 4)
PICK_COUNTS = {0x0040F62A: ROW_COUNT, 0x0040FAE0: 2, 0x0040FE68: 2}
ROW_LENGTH_VA = 0x0040F662
PLACES = (0x00410575, *LOAD_POINT)
WAITING_SPOTS = (0x0040FF2C, *LOAD_POINT)
ROW_TABLES = ((0x0040F63F, *clip_tables.ADD_EDX), (0x0040F651, *clip_tables.ADD_ECX))
CLASS_TWO_SOLVED = (0x0040F5F0, bytes.fromhex("803d85ce4300"), 1)
WAY_IN_VA = 0x0040FA3A
FIRST_VISIT_VAS = (0x0040FA66, 0x0040FA85, 0x0040FAA4, 0x0040FAC3)
GREETING_VAS = (
    (0x0040FAFA, 0x0040FB19, 0x0040FB38, 0x0040FB57),
    (0x0040FB78, 0x0040FB97, 0x0040FBB6, 0x0040FBD5),
)
TURTLE_HINT_VA = 0x004106A0
IDLE_VA = 0x004106CE
RABBIT_HINT_VA = 0x004106F9
SINGER_HINT_VA = 0x0041072B
FAREWELL_VA = 0x00410672
WRONG_DAY_FIRST_VAS = (0x0040FE82, 0x0040FEA3)
WRONG_DAY_LAST_VAS = (0x0040FEC4, 0x0040FEE3)
SOLVED_VAS = (0x0040FE19, 0x0040FE38)
HOP_TRACK_VA = 0x0040EF9C
HOP_CLIP_VA = 0x0040FDB2
HOP_MIDDLE_FRAME_VA = 0x0040FD2B
HOP_EARLY_STEP_VAS = (0x0040FD32, 0x0040FD37, 0x0040FD3C)
HOP_LATE_STEP_VAS = (0x0040FD43, 0x0040FD48, 0x0040FD4D)
TURTLE_SOUND_VA = 0x0040EEFC
SPLASH_SOUND_VA = 0x0040EF0C
WILDLIFE_SOUND_VAS = (0x0040EF3C, 0x0040EF4C, 0x0040EF5C)


def read_table(image, resource_index):
    def lines(addresses):
        return clip_tables.read_lines(image, SPEAKERS, addresses)

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    clip_tables.require_count(image, ROW_LENGTH_VA, SPOT_COUNT, COMPARE_EBX)
    question = lines((TURTLE_HINT_VA,))
    if lines((IDLE_VA,)) != question:
        raise DataTableError("the turtle's hint and the idle line of the week days differ")
    return {
        "places": read_points(image, PLACES, DAY_COUNT),
        "waiting_spots": read_points(image, WAITING_SPOTS, SPOT_COUNT),
        "rows": [read_rows(image, row) for row in ROW_TABLES],
        "solved_for_class_two": table_readers.read_code_immediate(image, *CLASS_TWO_SOLVED),
        "first_visit": lines((WAY_IN_VA, *FIRST_VISIT_VAS)),
        "greetings": [lines((WAY_IN_VA, *variant)) for variant in GREETING_VAS],
        "first_visit_question": question,
        "hints": {TURTLE: [question], RABBIT: [lines((RABBIT_HINT_VA,))], SINGER: [lines((SINGER_HINT_VA,))]},
        "farewell": [lines((FAREWELL_VA,))],
        "wrong": [read_wrong(image, day) for day in range(DAY_COUNT)],
        "solved_lines": lines(SOLVED_VAS),
        "hop": read_hop(image),
        "turtle_sound": table_readers.read_key(image, TURTLE_SOUND_VA),
        "splash_sound": table_readers.read_key(image, SPLASH_SOUND_VA),
        "wildlife_sounds": [table_readers.read_key(image, address) for address in WILDLIFE_SOUND_VAS],
    }


def read_points(image, row, count):
    return [list(point) for point in itertools.batched(table_readers.read_indexed_table(image, row, 2 * count), 2)]


def read_rows(image, row):
    return [list(days) for days in itertools.batched(table_readers.read_indexed_table(image, row, ROW_COUNT * SPOT_COUNT), SPOT_COUNT)]


def read_day_line(image, address, day, reader):
    speaker, clip = clip_tables.read_spoken(image, SPEAKERS, address, reader, offset=day)
    return {"speaker": speaker, "clip": clip}


def read_wrong(image, day):
    day_first, plain_last = WRONG_DAY_FIRST_VAS
    plain_first, day_last = WRONG_DAY_LAST_VAS
    return [
        [
            read_day_line(image, day_first, day, clip_tables.ADD_EBX),
            clip_tables.read_line(image, SPEAKERS, plain_last),
        ],
        [
            clip_tables.read_line(image, SPEAKERS, plain_first),
            read_day_line(image, day_last, day, clip_tables.ADD_EBX),
        ],
    ]


def read_hop(image):
    def steps(addresses):
        return [table_readers.read_code_immediate(image, address, *SUBTRACT_EDX) for address in addresses]

    frames = [
        *itertools.accumulate(steps(HOP_EARLY_STEP_VAS)),
        table_readers.read_code_immediate(image, HOP_MIDDLE_FRAME_VA, *COMPARE_EDX),
        *itertools.accumulate(steps(HOP_LATE_STEP_VAS)),
    ]
    return {
        "track": table_readers.read_key(image, HOP_TRACK_VA),
        "days": [
            {"frame": frame, **read_day_line(image, HOP_CLIP_VA, day, ADD_EAX)} for day, frame in enumerate(frames)
        ],
    }


def speeches_of(table):
    return [
        table["first_visit"],
        *table["greetings"],
        table["first_visit_question"],
        *(variant for variants in table["hints"].values() for variant in variants),
        *table["farewell"],
        *(variant for variants in table["wrong"] for variant in variants),
        table["solved_lines"],
        table["hop"]["days"],
    ]


def resource_keys_of(table):
    clips = {line["clip"] for speech in speeches_of(table) for line in speech}
    return clip_tables.merge_kinds(
        {entries.SOUND: {table["turtle_sound"], table["splash_sound"], *table["wildlife_sounds"]}},
        clip_tables.clip_kinds(clips | {table["hop"]["track"]}),
    )


def validate(table, resource_index):
    for row in itertools.chain(*table["rows"]):
        days = [day for day in row if day != NO_DAY]
        if len(set(days)) != len(days) or not set(days) <= set(range(DAY_COUNT)):
            raise DataTableError(f"a week cannot miss the days {row}")
    hop = table["hop"]
    frames = [day["frame"] for day in hop["days"]]
    if len(frames) != DAY_COUNT or frames != sorted(set(frames)):
        raise DataTableError(f"the hop names the days at frames {frames}")
    if frames[-1] >= sounds.decode_track(resource_index[entries.TRACK][hop["track"]]).frame_count:
        raise DataTableError("the hop ends before the last day")
