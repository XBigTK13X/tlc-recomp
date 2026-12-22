from pipeline.games.rrk import table_readers
from pipeline.games.rrk.table_readers import DataTableError

BOARD_COUNT = 10
BRIDGE_TABLES = {
    "small": {"address": 0x004AD120, "rows": 43, "width": 4, "fewest_missing": 2},
    "large": {"address": 0x004AD1D8, "rows": 80, "width": 6, "fewest_missing": 4},
}
LEVEL_COUNT = 4
KINDS = ("logs", "turtles", "grass")
COUNT_VAS = {"cells": 0x004AD941, "logs": 0x004AD949, "turtles": 0x004AD951, "grass": 0x004AD959}
LAYOUT_TABLES = ((0x004AD700, 0x27), (0x004AD728, 0x38), (0x004AD760, 0xA2), (0x004AD808, 0xD8))
CORNER_CELLS = (8, 16, 25)
CARRY_DX_VA = 0x004AD962
CARRY_DX_COUNT = 51
UI_STRING_VAS = {
    "scrapbook_print_title": 0x004AE2DC,
    "scrapbook_season_summer": 0x004AE30C,
    "scrapbook_season_autumn": 0x004AE304,
    "scrapbook_season_winter": 0x004AE2FC,
    "scrapbook_season_spring": 0x004AE2F4,
}


def read_tables(image, loaded):
    return {"bridge_layouts": read_bridge_layouts(image), "number_lumber": read_number_lumber(image)}


def read_ui_strings(image):
    return {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}


def read_bytes_table(image, virtual_address, count):
    return table_readers.read_int_table(image, virtual_address, count, "B")


def read_bridge_layouts(image):
    layouts = {}
    for size, table in BRIDGE_TABLES.items():
        values = read_bytes_table(image, table["address"], table["rows"] * table["width"])
        layouts[size] = split_rows(values, table["width"])
    return layouts


def read_number_lumber(image):
    counts = {name: read_bytes_table(image, address, LEVEL_COUNT) for name, address in COUNT_VAS.items()}
    levels = []
    for index, (address, size) in enumerate(LAYOUT_TABLES):
        level = {name: values[index] for name, values in counts.items()}
        width = sum(level[kind] for kind in KINDS)
        if width == 0 or size % width:
            raise DataTableError(f"number_lumber level {index + 1} layouts do not split into rows of {width}")
        level["layouts"] = [split_kinds(row, level) for row in split_rows(read_bytes_table(image, address, size), width)]
        levels.append(level)
    carry_dx = table_readers.read_int_table(image, CARRY_DX_VA, CARRY_DX_COUNT, "h")
    return {"levels": levels, "carry_dx": carry_dx}


def split_rows(values, width):
    return [values[start : start + width] for start in range(0, len(values), width)]


def split_kinds(row, level):
    layout = {}
    start = 0
    for kind in KINDS:
        layout[kind] = row[start : start + level[kind]]
        start += level[kind]
    return layout


def resource_keys_of(tables):
    return {}


def validate(tables, loaded):
    validate_bridge_layouts(tables["bridge_layouts"])
    validate_number_lumber(tables["number_lumber"])


def validate_bridge_layouts(layouts):
    for size, rows in layouts.items():
        for row in rows:
            missing = [board for board in row if board]
            require(all(board < BOARD_COUNT for board in row), f"{size} bridge board is out of range")
            require(len(missing) == len(set(missing)), f"{size} bridge row repeats a board")
            require(len(missing) >= BRIDGE_TABLES[size]["fewest_missing"], f"{size} bridge row misses too few boards")


def validate_number_lumber(table):
    for level_number, level in enumerate(table["levels"], start=1):
        for layout in level["layouts"]:
            cells = [cell for kind in KINDS for cell in layout[kind]]
            require(
                all(1 < cell <= level["cells"] and cell not in CORNER_CELLS for cell in cells),
                f"number_lumber level {level_number} cell is off the river",
            )
            require(len(cells) == len(set(cells)), f"number_lumber level {level_number} row repeats a cell")


def require(condition, message):
    if not condition:
        raise DataTableError(message)
