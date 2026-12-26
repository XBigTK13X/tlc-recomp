import struct

from pipeline.games.rrs import science_tables
from pipeline.tests.test_rrs_compositions import composition_blob
from pipeline.tests.test_rrs_sequences import SMALL_CEL, sequence_blob
from pipeline.tests.test_rrs_texts import text_blob

COMPOSITION = 2800
TEXT = 2801
FIRST_MUSIC = 2810
SHORT_CLIP = 2820
LONG_CLIPS = (2821, 2822, 2823)
READINGS = (2830, 2831, 2832)
LEFT_COUNT = 2
RIGHT_COUNT = 1
SECTION_COUNT = LEFT_COUNT + RIGHT_COUNT
LEFT_BUTTON = science_tables.LEFT_BUTTONS[0]
RIGHT_BUTTON = science_tables.RIGHT_BUTTONS[0]
PICTURE = science_tables.PICTURES[0]
BOARD_NUMBERS = (
    science_tables.HELPER,
    science_tables.READ_BUTTON,
    LEFT_BUTTON,
    RIGHT_BUTTON,
    -LEFT_BUTTON,
    -RIGHT_BUTTON,
    PICTURE,
    -science_tables.BOOK_REGION,
)
SITE_VALUES = {science_tables.FIRST_MUSIC: FIRST_MUSIC, science_tables.MUSIC_SHIFT: 2}


def science_writes(heap):
    tables = science_tables

    def per_level(*codes):
        pointer = heap.add(struct.pack(f"<{len(codes)}h", *codes))
        return struct.pack(f"<{tables.LEVEL_COUNT}i", *[pointer] * tables.LEVEL_COUNT)

    first, second, third = LONG_CLIPS
    writes = {
        tables.LEVEL_TABLE_VA: struct.pack("<4i", COMPOSITION, LEFT_COUNT, RIGHT_COUNT, TEXT) * tables.LEVEL_COUNT,
        tables.SHORT_LINES_VA: per_level(-131, SHORT_CLIP, -122, 0),
        tables.LONG_LINES_VA: per_level(-131, first, -132, second, -133, third, -122, 0),
        tables.READINGS_VA: per_level(*READINGS, -500),
    }
    return {**writes, **heap.writes}


def add_science_resources(resources):
    resources["COMB"][f"BEZEL:{COMPOSITION}"] = board()
    resources["TEXT"][f"BEZEL:{TEXT}"] = passages()
    resources["ASEQ"][f"BEZEL:{PICTURE}"] = picture_sheet()


def board(numbers=BOARD_NUMBERS):
    return composition_blob([(number, 0, 0, 5, 5, ()) for number in numbers])


def passages(section_count=SECTION_COUNT, line="aa ~bb~"):
    lines = []
    for section in range(1, section_count + 1):
        lines += [f"&{section},0", "&T,0,0,90,90,0,30,l", line]
    return text_blob(*lines, "&")


def picture_sheet(cel_count=SECTION_COUNT):
    events = [(0, 0, index, 0) for index in range(cel_count)]
    return sequence_blob([(0, 0, -4, 0), *events, (0, 0, -2, 0), (0, 0, -1, 0)], cels=[SMALL_CEL] * cel_count)
