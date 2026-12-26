from pipeline.games.rrs import compositions, sequences
from pipeline.games.rrs.table_readers import (
    PUSH_BYTE,
    PUSH_DWORD,
    DataTableError,
    read_code_immediate,
    read_pointer_list,
    read_pointers,
    read_rows,
    read_table,
    read_word_list,
    require_numbered_sections,
    resource_key,
    speech_steps,
)

FILES = ("MMIRROR", "LLSPCH")
LEVEL_COUNT = 12
LEVEL_TABLE_VA = 0x00481C3C
LEVEL_COLUMN_COUNT = 4
LEVEL_MUSIC_VA = 0x004827EC
OPENING_LINES_VA = 0x0048257C
RETURNING_LINES_VA = 0x004825AC
IDLE_LINES_VA = 0x004826A4
EXPLANATION_WAITS_VA = 0x004826D8
EXPLANATION_VAS = {
    "explain_left": {"first": 0x0048270C, "later": 0x00482740},
    "explain_right": {"first": 0x00482774, "later": 0x004827A8},
}
BOARD_CUES = {
    -110: "sam",
    -130: "host",
    -140: "demo_starts",
    -141: "demo_next",
    -142: "demo_points",
    -143: "demo_rests",
    -144: "demo_ends",
    -146: "explain_left",
    -147: "explain_right",
}
DEMO_CUES = {"demo_starts", "demo_next", "demo_points", "demo_rests", "demo_ends"}
DEMO_CUE_COUNTS = {"demo_starts": 1, "demo_points": 2, "demo_ends": 1}
DEMO_PICTURE_ROW = 4

HALL_INTRODUCTIONS_VA = 0x00482B98
HALL_REMINDERS_VA = 0x00482B3C
HALL_CHOICES = {
    "praise": (0x00482BF0, (0x00428EB5, *PUSH_BYTE)),
    "door_lines": (0x00482C18, (0x00428EE7, *PUSH_BYTE)),
    "sam_lines": (0x00482C30, (0x00428FBA, *PUSH_BYTE)),
}
HALL_MUSIC = (0x0042996A, *PUSH_DWORD)
HALL_CUES = {-110: "sam", -130: "visitor", -122: "visitor_leaves"}


def read_tables(image, loaded):
    return {"mirror": read_board(image, loaded), "mirror_hall": read_hall(image, loaded)}


def read_ui_strings(image, loaded):
    return {}


def read_board(image, loaded):
    return {
        "levels": read_levels(image, loaded),
        "opening_lines": _board_lines(image, loaded, read_pointers(image, OPENING_LINES_VA, LEVEL_COUNT)),
        "returning_lines": _board_lines(image, loaded, read_pointers(image, RETURNING_LINES_VA, LEVEL_COUNT)),
        "idle_lines": _same_for_all_levels(
            "idle lines",
            [
                _board_lines(image, loaded, read_pointer_list(image, pointer))
                for pointer in read_level_pointers(image, IDLE_LINES_VA)
            ],
        ),
        **{
            name: {
                visit: _board_lines(image, loaded, read_level_pointers(image, address))
                for visit, address in addresses.items()
            }
            for name, addresses in EXPLANATION_VAS.items()
        },
        "explanation_waits": _same_for_all_levels(
            "explanation waits", _board_lines(image, loaded, read_level_pointers(image, EXPLANATION_WAITS_VA))
        ),
    }


def read_levels(image, loaded):
    rows = read_rows(image, LEVEL_TABLE_VA, LEVEL_COUNT, LEVEL_COLUMN_COUNT, "i")
    music = read_table(image, LEVEL_MUSIC_VA, LEVEL_COUNT)
    return [
        {
            "composition": resource_key(loaded, FILES, "COMB", composition),
            "left_count": left_count,
            "right_count": right_count,
            "text": resource_key(loaded, FILES, "TEXT", text),
            "music": resource_key(loaded, FILES, "WAVE", level_music),
        }
        for (composition, left_count, right_count, text), level_music in zip(rows, music, strict=True)
    ]


def read_level_pointers(image, address):
    pointers = read_pointer_list(image, address)
    if len(pointers) != LEVEL_COUNT:
        raise DataTableError(f"pointer list at 0x{address:08X} has {len(pointers)} levels instead of {LEVEL_COUNT}")
    return pointers


def _board_lines(image, loaded, pointers):
    return [
        speech_steps(loaded, FILES, read_word_list(image, pointer), BOARD_CUES, lip_sync=False) for pointer in pointers
    ]


def _same_for_all_levels(name, values):
    if any(value != values[0] for value in values):
        raise DataTableError(f"the mirror {name} differ between levels")
    return values[0]


def read_hall(image, loaded):
    def speeches(pointers):
        return [speech_steps(loaded, FILES, read_word_list(image, pointer), HALL_CUES) for pointer in pointers]

    return {
        "introductions": speeches(read_pointers(image, HALL_INTRODUCTIONS_VA, LEVEL_COUNT)),
        "reminders": speeches(read_pointer_list(image, HALL_REMINDERS_VA)),
        **{
            name: speeches(read_pointers(image, address, read_code_immediate(image, *count_site)))
            for name, (address, count_site) in HALL_CHOICES.items()
        },
        "music": resource_key(loaded, FILES, "WAVE", read_code_immediate(image, *HALL_MUSIC)),
    }


def validate(tables, loaded):
    board = tables["mirror"]
    for index, level in enumerate(board["levels"]):
        require_numbered_sections(f"mirror level {index}", level, loaded)
        _validate_demonstration(index, level, board["opening_lines"][index], loaded)
    if any(DEMO_CUES & set(cues_in(steps)) for steps in board["returning_lines"]):
        raise DataTableError("a returning line of the mirror holds a demonstration cue")
    for name in EXPLANATION_VAS:
        for steps in (steps for lists in board[name].values() for steps in lists):
            if [cue for cue in cues_in(steps) if cue in EXPLANATION_VAS] != [name]:
                raise DataTableError(f"a list of {name} does not show its own picture once")
    _validate_hall(tables["mirror_hall"])


def cues_in(steps):
    return [step["cue"] for step in steps if "cue" in step]


def _validate_demonstration(index, level, steps, loaded):
    cues = [cue for cue in cues_in(steps) if cue in DEMO_CUES]
    if not cues:
        return
    composition_key = level["composition"]
    row = compositions.parse(loaded["resources"]["COMB"][composition_key])["rows"][DEMO_PICTURE_ROW]
    sheet_key = resource_key(loaded, FILES, "ASEQ", row["number"])
    cel_count = sequences.parse(loaded["resources"]["ASEQ"][sheet_key])["cel_count"]
    expected = {**DEMO_CUE_COUNTS, "demo_next": cel_count - 1}
    counts = {cue: cues.count(cue) for cue in expected}
    if counts != expected or (cues[0], cues[-1]) != ("demo_starts", "demo_ends"):
        raise DataTableError(f"mirror level {index} has the demonstration cues {cues} for {cel_count} pictures")


def _validate_hall(hall):
    for name in ("introductions", "reminders", *HALL_CHOICES):
        speaker = "sam" if name == "sam_lines" else "visitor"
        expected = [speaker, "visitor_leaves"] if name == "praise" else [speaker]
        for steps in hall[name]:
            if cues_in(steps) != expected or "cue" not in steps[0] or (name == "praise" and "cue" not in steps[-1]):
                raise DataTableError(f"a list of the mirror hall {name} has the cues {cues_in(steps)}")
