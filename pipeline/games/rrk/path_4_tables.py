from pipeline.games.rrk import table_readers
from pipeline.games.rrk.table_readers import DataTableError

CLUE_LIBRARY = "Path4D"
CLUE_SOUND_NAME = "SND_BYBCL%03d"
LEVEL_TABLES = (
    {"address": 0x004AE8B8, "cells": 25, "empty_cells": (7, 9, 17, 19)},
    {"address": 0x004AE9F0, "cells": 25, "empty_cells": (12, 14)},
    {"address": 0x004AEB28, "cells": 36, "empty_cells": ()},
    {"address": 0x004AED20, "cells": 36, "empty_cells": ()},
)
CLUE_KIND_VA = 0x004AEF60
CLUE_KIND_COUNT = 217
CLUE_LETTERS = "ncudlrb"
UI_STRING_VAS = {
    "paint_print_title": 0x004AF7E8,
    "paint_picture_0": 0x004AF874,
    "paint_picture_1": 0x004AF86C,
    "paint_picture_2": 0x004AF860,
    "paint_picture_3": 0x004AF854,
    "paint_picture_4": 0x004AF844,
    "paint_picture_5": 0x004AF834,
    "paint_picture_6": 0x004AF828,
    "paint_picture_7": 0x004AF814,
    "paint_picture_8": 0x004AF808,
    "paint_picture_9": 0x004AF800,
}


def read_tables(image, loaded):
    return {"get_your_bearings": read_get_your_bearings(image)}


def read_ui_strings(image):
    return {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}


def read_get_your_bearings(image):
    ends = [table["address"] for table in LEVEL_TABLES[1:]] + [CLUE_KIND_VA]
    levels = [{"cells": read_cell_records(image, table, end)} for table, end in zip(LEVEL_TABLES, ends)]
    return {"levels": levels, "clue_kinds": read_clue_kinds(image)}


def read_cell_records(image, table, end):
    address = table_readers.require_section(image, table["address"], table_readers.DATA_SECTION)
    cells = []
    for number in range(1, table["cells"] + 1):
        found_number, pair_count = image.read_bytes(address, 2)
        if found_number != number:
            raise DataTableError(f"record at 0x{address:08X} is numbered {found_number}, not {number}")
        values = image.read_bytes(address + 2, 2 * pair_count)
        cells.append([[values[ii], values[ii + 1]] for ii in range(0, len(values), 2)])
        address += 2 + len(values)
    if address > end:
        raise DataTableError(f"records from 0x{table['address']:08X} run past 0x{end:08X}")
    return cells


def read_clue_kinds(image):
    values = table_readers.read_int_table(image, CLUE_KIND_VA, 2 * CLUE_KIND_COUNT, "B")
    return [[values[ii], chr(values[ii + 1])] for ii in range(0, len(values), 2)]


def resource_keys_of(tables):
    return {}


def validate(tables, loaded):
    table = tables["get_your_bearings"]
    clue_kinds = table["clue_kinds"]
    require(all(letter in CLUE_LETTERS for _, letter in clue_kinds), "get_your_bearings clue letter is unknown")
    sounds = set()
    for level_number, (level, layout) in enumerate(zip(table["levels"], LEVEL_TABLES), start=1):
        label = f"get_your_bearings level {level_number}"
        empty_cells = tuple(number for number, pairs in enumerate(level["cells"], start=1) if not pairs)
        require(empty_cells == layout["empty_cells"], f"{label} has the wrong empty cells")
        for sound, clue in (pair for pairs in level["cells"] for pair in pairs):
            require(max(sound, clue) < len(clue_kinds), f"{label} clue number is out of range")
            require(clue_kinds[sound] == clue_kinds[clue], f"{label} pair mixes two clue kinds")
            sounds.add(sound)
    for sound in sorted(sounds):
        table_readers.resource_key(loaded, CLUE_LIBRARY, CLUE_SOUND_NAME % sound)


def require(condition, message):
    if not condition:
        raise DataTableError(message)
