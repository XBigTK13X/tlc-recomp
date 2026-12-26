import struct

from pipeline.games.rrs import journal_tables
from pipeline.tests.test_rrs_compositions import composition_blob
from pipeline.tests.test_rrs_sequences import SMALL_CEL, sequence_blob
from pipeline.tests.test_rrs_texts import text_blob

COMPOSITION = 2900
TEXT = 2910
MUSIC = 2920
WORD_LIST = 2930
MARKER = 2940
CLIP = 2950
REGION_CLIP = 2970
SITE_VALUES = {
    journal_tables.FIRST_COMPOSITION: COMPOSITION,
    journal_tables.FIRST_TEXT: TEXT,
    journal_tables.FIRST_MUSIC: MUSIC,
    journal_tables.WORD_LIST: WORD_LIST,
}


def journal_writes(heap):
    tables = journal_tables

    def pointers(*lists):
        return struct.pack(f"<{len(lists)}I", *[heap.add(struct.pack(f"<{len(codes)}h", *codes)) for codes in lists])

    reminders = [(CLIP + offset, 0) for offset in range(10, 16)]
    region_lines = [(2, REGION_CLIP + 2 * region, REGION_CLIP + 2 * region + 1) for region in range(tables.REGION_COUNT)]
    markers = [MARKER + region for region in range(tables.REGION_COUNT)]
    writes = {
        tables.INTRODUCTIONS_VA: pointers((CLIP, CLIP + 1, 0), (CLIP + 2, 0), (CLIP + 3, 0)),
        tables.RETURN_LINES_VA: struct.pack("<2h", CLIP + 4, 0),
        tables.REMINDER_COUNT_VA: struct.pack("<i", tables.REMINDER_COUNT),
        tables.REMINDERS_VA: pointers(*reminders),
        tables.REGION_LINES_VA: pointers(*region_lines),
        tables.REGION_MARKERS_VA: struct.pack(f"<{tables.REGION_COUNT}h", *markers),
    }
    return {**writes, **heap.writes}


def add_journal_resources(resources):
    for level in range(journal_tables.LEVEL_COUNT):
        resources["COMB"][f"BEZEL:{COMPOSITION + level}"] = board(level)
        resources["TEXT"][f"BEZEL:{TEXT + level}"] = page(level + 1)
    for region in range(journal_tables.REGION_COUNT):
        resources["ASEQ"][f"BEZEL:{MARKER + region}"] = marker_sheet()
    resources["TEXT"][f"BEZEL:{WORD_LIST}"] = word_list()


def board(level, dropped=(), added=()):
    first = level * journal_tables.REGIONS_PER_LEVEL
    numbers = [*journal_tables.SINGLE_ROWS, MARKER + first, MARKER + first + 1]
    numbers += [-(first + 1), -(first + 1), -(first + 2), -journal_tables.RECORDER_REGION]
    numbers = [number for number in numbers if number not in dropped]
    return composition_blob([(number, 0, 0, 5, 5, ()) for number in (*numbers, *added)])


def page(section, typing_area=True):
    area = ["&I,50,0,90,90,0,25,l", "aa"] if typing_area else []
    return text_blob(f"&{section},0", "&T,0,0,40,90,0,25,l", "bb", *area, "&")


def marker_sheet(cel_count=1):
    return sequence_blob([(0, 0, 0, 0), (0, 0, -1, 0)], cels=[SMALL_CEL] * cel_count)


def word_list(phrases=('"a b"', '"c d"'), word_count=journal_tables.WORD_LIST_MINIMUM):
    return text_blob(*phrases, *[f"w{number}" for number in range(word_count)], "*")
