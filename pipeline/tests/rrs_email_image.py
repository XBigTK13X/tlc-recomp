import struct

from pipeline.games.rrs import email_tables
from pipeline.tests.test_rrs_compositions import composition_blob
from pipeline.tests.test_rrs_texts import text_blob

COMPOSITION = 3000
TEXT = 3010
MUSIC = 3020
TALK_CLIP = 3030
SAM_CLIP = 3031
WRONG_CLIP = 3040
INCOMPLETE_CLIP = 3046
TRAY_SHEETS = (3060, 3061)
SIDE_CODES = (1, 2, 2, 1, 1, 2)
FIRST_EVENTS = (2, 8)
BAD_LISTS_VA = 0x0049FC00
PAUSE_LIST_VA, SILENT_LIST_VA, NO_LIPS_LIST_VA, UNKNOWN_CUE_LIST_VA = range(BAD_LISTS_VA, BAD_LISTS_VA + 64, 16)
WRONG_SITES = [site for sites in email_tables.WRONG_LINES for site in sites.values()]
SITE_VALUES = {
    email_tables.FIRST_COMPOSITION: COMPOSITION,
    email_tables.FIRST_TEXT: TEXT,
    email_tables.MUSIC: MUSIC,
    **{site: WRONG_CLIP + index for index, site in enumerate(WRONG_SITES)},
    **{site: INCOMPLETE_CLIP + index for index, site in enumerate(email_tables.INCOMPLETE_LINES)},
}


def words(*values):
    return struct.pack(f"<{len(values)}h", *values)


def email_writes(heap):
    tables = email_tables

    def pointers(*addresses):
        return struct.pack(f"<{len(addresses)}I", *addresses)

    accepted = {code: heap.add(words(first, first + 5, 0)) for code, first in zip((1, 2), FIRST_EVENTS, strict=True)}
    blanks = heap.add(pointers(*[accepted[code] for code in SIDE_CODES]))
    sides = heap.add(words(*SIDE_CODES))
    helper = heap.add(words(-151, -150, TALK_CLIP, -157, -110, TALK_CLIP, 0))
    sam = heap.add(words(-110, SAM_CLIP, 0))
    pair = heap.add(pointers(helper, sam, 0))
    single = heap.add(pointers(helper, 0))
    row = (tables.WORD_COUNT, TRAY_SHEETS[0], FIRST_EVENTS[0], TRAY_SHEETS[1], FIRST_EVENTS[1])
    writes = {
        tables.ACCEPTED_VA: pointers(*[blanks] * tables.LEVEL_COUNT),
        tables.BLANK_SIDES_VA: pointers(*[sides] * tables.LEVEL_COUNT),
        tables.TRAY_TABLE_VA: struct.pack("<5i", *row) * tables.LEVEL_COUNT,
        tables.INTRODUCTIONS_VA: pointers(*[helper] * tables.LEVEL_COUNT),
        tables.RETURN_LINES_VA: pointers(*[sam] * tables.LEVEL_COUNT),
        tables.IDLE_LINES_VA: pointers(*[pair] * tables.LEVEL_COUNT),
        tables.HELP_LINES_VA: pointers(*[pair] * tables.LEVEL_COUNT),
        tables.HELPER_LINES_VA: pointers(*[single] * tables.LEVEL_COUNT),
        tables.VERDICTS_VA: pointers(helper, sam),
        tables.REMINDER_VA: pointers(sam),
        PAUSE_LIST_VA: words(-110, -5, SAM_CLIP, 0),
        SILENT_LIST_VA: words(-151, SAM_CLIP, 0),
        NO_LIPS_LIST_VA: words(-150, SAM_CLIP, 0),
        UNKNOWN_CUE_LIST_VA: words(-155, 0),
    }
    return {**writes, **heap.writes}


def add_email_resources(resources):
    for level in range(email_tables.LEVEL_COUNT):
        resources["COMB"][f"BEZEL:{COMPOSITION + level}"] = board()
        resources["TEXT"][f"BEZEL:{TEXT + level}"] = letter(level + 1)
    resources["LIPS"][f"BEZEL:{TALK_CLIP}"] = b""


def board(dropped=(), added=(), swapped=False, late=False):
    singles = [*TRAY_SHEETS, *email_tables.SINGLE_ROWS]
    tiles = [TRAY_SHEETS[code - 1] + email_tables.TILE_SHEET_OFFSET for code in SIDE_CODES]
    if swapped:
        tiles.reverse()
    split = email_tables.FIRST_BLANK_ROW + late
    numbers = [*singles[:split], *tiles, *singles[split:], -email_tables.HELPER_REGION, *added]
    return composition_blob([(number, 0, 0, 5, 5, ()) for number in numbers if number not in dropped])


def letter(section, blank_count=email_tables.BLANK_COUNT):
    spots = [f"&G,0,{index},0,9,9" for index in range(blank_count)]
    return text_blob(f"&{section},0", *spots, "&T,0,0,90,90,0,25,l", "aa", "&")
