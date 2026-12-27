from pipeline.games.rrs import compositions, texts
from pipeline.games.rrs.table_readers import (
    ADD_EAX,
    ADD_EDI,
    MOVE_CURRENT_CLIP,
    PUSH_DWORD,
    DataTableError,
    read_code_immediate,
    read_pointer_list,
    read_pointers,
    read_rows,
    read_table,
    read_word_list,
    resource_key,
    speech_steps,
)

FILES = ("EMAIL", "EMSPCH")
LEVEL_COUNT = 3
BLANK_COUNT = 6
WORD_COUNT = 6
FIRST_COMPOSITION = (0x0041A7B7, *ADD_EAX)
FIRST_TEXT = (0x0041A9E4, *ADD_EDI)
MUSIC = (0x0041A6F3, *PUSH_DWORD)
TRAY_TABLE_VA = 0x004805CC
TRAY_COLUMN_COUNT = 5
TILE_SHEET_OFFSET = 5
BLANK_SIDES_VA = 0x004805BC
SIDES = {1: "left", 2: "right"}
ACCEPTED_VA = 0x00480580
INTRODUCTIONS_VA = 0x00480678
RETURN_LINES_VA = 0x00480684
IDLE_LINES_VA = 0x004806B0
HELP_LINES_VA = 0x00480714
HELPER_LINES_VA = 0x00480840
VERDICTS_VA = 0x00480744
VERDICT_COUNT = 2
REMINDER_VA = 0x00480758
WRONG_LINES = (
    {"left": (0x0041C25C, *MOVE_CURRENT_CLIP), "right": (0x0041C267, *MOVE_CURRENT_CLIP)},
    {"left": (0x0041C276, *MOVE_CURRENT_CLIP), "right": (0x0041C281, *MOVE_CURRENT_CLIP)},
    {"left": (0x0041C290, *MOVE_CURRENT_CLIP), "right": (0x0041C29B, *MOVE_CURRENT_CLIP)},
)
INCOMPLETE_LINES = ((0x0041CB39, *MOVE_CURRENT_CLIP), (0x0041CB44, *MOVE_CURRENT_CLIP))
SAM = "sam"
TALK = "talk"
CUES = {
    -110: SAM,
    -150: TALK,
    -151: "arrive",
    -152: "gesture_offer",
    -153: "gesture_read",
    -154: "gesture_cheer",
    -156: "gesture_greet",
    -157: "leave",
}
TRAY_BUTTONS = (3401, 3402)
BUTTONS = (3403, 3404, 3408, 3409)
MARKERS = (3418, 3419)
HELPER_SHEETS = tuple(range(3420, 3428))
SINGLE_ROWS = (*TRAY_BUTTONS, *BUTTONS, *MARKERS, *HELPER_SHEETS)
HELPER_REGION = 150
FIRST_BLANK_ROW = 10


def read_tables(image, loaded):
    return {
        "email": {
            "levels": read_levels(image, loaded),
            "introductions": _lists(image, loaded, read_pointers(image, INTRODUCTIONS_VA, LEVEL_COUNT)),
            "return_lines": _lists(image, loaded, read_pointers(image, RETURN_LINES_VA, LEVEL_COUNT)),
            "idle_lines": _lists_by_level(image, loaded, IDLE_LINES_VA),
            "help_lines": _lists_by_level(image, loaded, HELP_LINES_VA),
            "helper_lines": _lists_by_level(image, loaded, HELPER_LINES_VA),
            "verdicts": _lists(image, loaded, read_pointers(image, VERDICTS_VA, VERDICT_COUNT)),
            "reminder": _lists(image, loaded, read_pointers(image, REMINDER_VA, 1))[0],
            "wrong_lines": [
                {side: _code_key(image, loaded, "WAVE", site) for side, site in sites.items()}
                for sites in WRONG_LINES
            ],
            "incomplete_lines": [_code_key(image, loaded, "WAVE", site) for site in INCOMPLETE_LINES],
        }
    }


def read_ui_strings(image, loaded):
    return {}


def read_levels(image, loaded):
    first_composition = read_code_immediate(image, *FIRST_COMPOSITION)
    first_text = read_code_immediate(image, *FIRST_TEXT)
    music = _code_key(image, loaded, "WAVE", MUSIC)
    rows = read_rows(image, TRAY_TABLE_VA, LEVEL_COUNT, TRAY_COLUMN_COUNT, "i")
    sides = [read_table(image, pointer, BLANK_COUNT) for pointer in read_pointers(image, BLANK_SIDES_VA, LEVEL_COUNT)]
    accepted = read_pointers(image, ACCEPTED_VA, LEVEL_COUNT)
    return [
        {
            "composition": resource_key(loaded, FILES, "COMB", first_composition + level),
            "text": resource_key(loaded, FILES, "TEXT", first_text + level),
            "section": level + 1,
            "music": music,
            "word_count": word_count,
            "trays": [_tray(loaded, left_sheet, left_event), _tray(loaded, right_sheet, right_event)],
            "blank_sides": [_side(level, code) for code in sides[level]],
            "accepted": [read_word_list(image, pointer) for pointer in read_pointers(image, accepted[level], BLANK_COUNT)],
        }
        for level, (word_count, left_sheet, left_event, right_sheet, right_event) in enumerate(rows)
    ]


def _tray(loaded, sheet, first_event):
    return {
        "sheet": resource_key(loaded, FILES, "ASEQ", sheet),
        "tile_sheet": resource_key(loaded, FILES, "ASEQ", sheet + TILE_SHEET_OFFSET),
        "first_event": first_event,
    }


def _side(level, code):
    if code not in SIDES:
        raise DataTableError(f"email level {level} has a blank for tray {code}")
    return SIDES[code]


def _code_key(image, loaded, type_name, site):
    return resource_key(loaded, FILES, type_name, read_code_immediate(image, *site))


def _lists_by_level(image, loaded, address):
    return [
        _lists(image, loaded, read_pointer_list(image, pointer)) for pointer in read_pointers(image, address, LEVEL_COUNT)
    ]


def _lists(image, loaded, pointers):
    return [_steps(image, loaded, pointer) for pointer in pointers]


def _steps(image, loaded, address):
    steps = speech_steps(loaded, FILES, read_word_list(image, address), CUES)
    speaker = None
    for step in steps:
        if "pause" in step:
            raise DataTableError(f"email list at 0x{address:08X} holds a pause")
        if "cue" in step:
            speaker = step["cue"] if step["cue"] in (SAM, TALK) else None
        elif speaker is None:
            raise DataTableError(f"email list at 0x{address:08X} has a clip without a speaker")
        elif speaker == SAM:
            step.pop("lips", None)
        elif "lips" not in step:
            raise DataTableError(f"email list at 0x{address:08X} has a helper clip without lips")
    return steps


def validate(tables, loaded):
    for index, level in enumerate(tables["email"]["levels"]):
        _validate_words(index, level)
        _validate_board(index, level, loaded)
        _validate_text(index, level, loaded)


def _tray_of(level, side):
    return level["trays"][list(SIDES.values()).index(side)]


def _validate_words(index, level):
    if level["word_count"] != WORD_COUNT:
        raise DataTableError(f"email level {index} has {level['word_count']} words in a tray instead of {WORD_COUNT}")
    for blank, (side, events) in enumerate(zip(level["blank_sides"], level["accepted"], strict=True)):
        first_event = _tray_of(level, side)["first_event"]
        if not set(events) <= set(range(first_event, first_event + WORD_COUNT)):
            raise DataTableError(f"email level {index} blank {blank} accepts words of another tray")


def _number(key):
    return int(key.partition(":")[2])


def _validate_board(index, level, loaded):
    rows = compositions.parse(loaded["resources"]["COMB"][level["composition"]])["rows"]
    shown = [row["number"] if row["kind"] == compositions.SEQUENCE else None for row in rows]
    for number in (*SINGLE_ROWS, *(_number(tray["sheet"]) for tray in level["trays"])):
        if shown.count(number) != 1:
            raise DataTableError(f"email level {index} has {shown.count(number)} rows of {number} instead of one")
    tiles = {_number(tray["tile_sheet"]) for tray in level["trays"]}
    found = [(row_index, number) for row_index, number in enumerate(shown) if number in tiles]
    expected = [_number(_tray_of(level, side)["tile_sheet"]) for side in level["blank_sides"]]
    if found != list(enumerate(expected, start=FIRST_BLANK_ROW)):
        raise DataTableError(f"email level {index} has the blanks {found}")
    regions = [row["number"] for row in rows if row["kind"] == compositions.REGION]
    if regions != [HELPER_REGION]:
        raise DataTableError(f"email level {index} has the regions {regions}")


def _validate_text(index, level, loaded):
    layout = texts.parse(loaded["resources"]["TEXT"][level["text"]])
    sections = [section for section in layout.get("sections", []) if section["section"][0] == level["section"]]
    if len(sections) != 1:
        raise DataTableError(f"email level {index} has {len(sections)} sections {level['section']} instead of one")
    names = [command["command"] for command in sections[0]["commands"]]
    if sorted(names) != ["hot_spot"] * BLANK_COUNT + ["text"]:
        raise DataTableError(f"email level {index} has the text commands {names}")
