from pipeline.games.rrs import compositions, sequences
from pipeline.games.rrs.table_readers import (
    ADD_ESI,
    SHIFT_ESI_RIGHT,
    DataTableError,
    read_code_immediate,
    read_pointers,
    read_rows,
    read_table,
    read_word_list,
    require_numbered_sections,
    resource_key,
    sound_keys,
    speech_steps,
)

FILES = ("SCIENCE", "SCSPCH")
LEVEL_COUNT = 12
LEVEL_TABLE_VA = 0x004800AC
LEVEL_COLUMN_COUNT = 4
PLAYED_LEVEL_STEP = 2
FIRST_MUSIC = (0x0041E279, *ADD_ESI)
MUSIC_SHIFT = (0x0041E133, *SHIFT_ESI_RIGHT)
SHORT_LINES_VA = 0x00480F70
LONG_LINES_VA = 0x00480F10
READINGS_VA = 0x00480FC4
CUES = {-131: "buttons_off", -132: "buttons_off", -133: "buttons_off", -122: "buttons_on"}
LINE_CLIP_COUNTS = {"short_lines": 1, "long_lines": 3}
LEFT_BUTTONS = (4010, 4013, 4015)
RIGHT_BUTTONS = (4011, 4014, 4016)
HELPER = 4017
READ_BUTTON = 4018
PICTURES = range(4100, 4106)
BOOK_REGION = 1


def read_tables(image, loaded):
    levels = read_levels(image, loaded)
    return {
        "science": {
            "levels": levels,
            "short_lines": _lines(image, loaded, SHORT_LINES_VA),
            "long_lines": _lines(image, loaded, LONG_LINES_VA),
            "readings": read_readings(image, loaded, levels),
        }
    }


def read_ui_strings(image, loaded):
    return {}


def read_levels(image, loaded):
    first_music = read_code_immediate(image, *FIRST_MUSIC)
    music_shift = read_code_immediate(image, *MUSIC_SHIFT)
    rows = read_rows(image, LEVEL_TABLE_VA, LEVEL_COUNT, LEVEL_COLUMN_COUNT, "i")
    return [
        {
            "composition": resource_key(loaded, FILES, "COMB", composition),
            "left_count": left_count,
            "right_count": right_count,
            "text": resource_key(loaded, FILES, "TEXT", text),
            "music": resource_key(loaded, FILES, "WAVE", first_music + (index >> music_shift)),
        }
        for index, (composition, left_count, right_count, text) in enumerate(rows)
    ]


def _lines(image, loaded, address):
    return [
        speech_steps(loaded, FILES, read_word_list(image, pointer), CUES, lip_sync=False)
        for pointer in read_pointers(image, address, LEVEL_COUNT)
    ]


def read_readings(image, loaded, levels):
    pointers = read_pointers(image, READINGS_VA, LEVEL_COUNT)
    return [
        sound_keys(loaded, FILES, read_table(image, pointer, section_count(level)))
        for pointer, level in zip(pointers, levels, strict=True)
    ]


def section_count(level):
    return level["left_count"] + level["right_count"]


def validate(tables, loaded):
    science = tables["science"]
    for index, level in enumerate(science["levels"]):
        _validate_text(index, level, loaded)
        if len(set(science["readings"][index])) != section_count(level):
            raise DataTableError(f"science level {index} reads two sections with one clip")
        if index % PLAYED_LEVEL_STEP == 0:
            _validate_board(index, level, loaded)
    for name, clip_count in LINE_CLIP_COUNTS.items():
        expected = ["buttons_off", "sound"] * clip_count + ["buttons_on"]
        for index, steps in enumerate(science[name]):
            found = [step.get("cue", "sound") if "pause" not in step else "pause" for step in steps]
            if found != expected:
                raise DataTableError(f"science level {index} has the {name} {found}")


def _validate_text(index, level, loaded):
    for section in require_numbered_sections(f"science level {index}", level, loaded):
        runs = [run for line in section["commands"][0]["lines"] for run in line]
        if not any(run["marked"] and run["text"].strip() for run in runs):
            raise DataTableError(f"science level {index} has a section without an underlined run")


def _validate_board(index, level, loaded):
    rows = compositions.parse(loaded["resources"]["COMB"][level["composition"]])["rows"]

    def numbers(kind, choices):
        return [row["number"] for row in rows if row["kind"] == kind and row["number"] in choices]

    buttons = [numbers(compositions.SEQUENCE, choices) for choices in (LEFT_BUTTONS, RIGHT_BUTTONS)]
    rectangles = [numbers(compositions.SEQUENCE_REGION, choices) for choices in (LEFT_BUTTONS, RIGHT_BUTTONS)]
    if [len(found) for found in buttons] != [1, 1] or rectangles != buttons:
        raise DataTableError(f"science level {index} has the buttons {buttons} and the click rectangles {rectangles}")
    singles = (
        (compositions.SEQUENCE, (HELPER,)),
        (compositions.SEQUENCE, (READ_BUTTON,)),
        (compositions.SEQUENCE, PICTURES),
        (compositions.REGION, (BOOK_REGION,)),
    )
    for kind, choices in singles:
        found = numbers(kind, choices)
        if len(found) != 1:
            raise DataTableError(f"science level {index} has {len(found)} rows of {kind} {choices[0]} instead of one")
    _validate_picture(index, level, numbers(compositions.SEQUENCE, PICTURES)[0], loaded)


def _validate_picture(index, level, number, loaded):
    sheet = sequences.parse(loaded["resources"]["ASEQ"][resource_key(loaded, FILES, "ASEQ", number)])
    count = section_count(level)
    shown = [event["code"] for event in sheet["tracks"][0][1 : count + 1]]
    if sheet["cel_count"] != count or shown != list(range(count)):
        raise DataTableError(f"science level {index} does not draw one cel for each of its {count} sections")
