from pipeline.games.rrs import compositions, sequences, texts
from pipeline.games.rrs.table_readers import (
    ADD_DI,
    LEA_EAX_EDI,
    PUSH_DWORD,
    DataTableError,
    read_code_immediate,
    read_counted_words,
    read_pointers,
    read_table,
    read_word_list,
    resource_key,
    sound_keys,
    speech_steps,
)

FILES = ("JOURNAL", "JPICSPCH")
LEVEL_COUNT = 3
REGION_COUNT = 6
REGIONS_PER_LEVEL = 2
FIRST_COMPOSITION = (0x0041FEA2, *LEA_EAX_EDI)
FIRST_TEXT = (0x0042039C, *LEA_EAX_EDI)
FIRST_MUSIC = (0x004207C2, *ADD_DI)
WORD_LIST = (0x004214CF, *PUSH_DWORD)
INTRODUCTIONS_VA = 0x00481360
RETURN_LINES_VA = 0x00481348
REMINDER_COUNT_VA = 0x00481384
REMINDERS_VA = 0x00481388
REMINDER_COUNT = 3
REGION_LINES_VA = 0x004813E8
REGION_MARKERS_VA = 0x00481400
SINGLE_ROWS = (3223, 3226, 3228, 3299)
RECORDER_REGION = 100
PHRASE_COUNT = 2
WORD_LIST_MINIMUM = 3000


def read_tables(image, loaded):
    return {
        "journal": {
            "levels": read_levels(image, loaded),
            "introductions": [_lines(image, loaded, pointer) for pointer in read_pointers(image, INTRODUCTIONS_VA, LEVEL_COUNT)],
            "return_lines": _lines(image, loaded, RETURN_LINES_VA),
            "reminders": read_reminders(image, loaded),
            "region_lines": [
                sound_keys(loaded, FILES, read_counted_words(image, pointer))
                for pointer in read_pointers(image, REGION_LINES_VA, REGION_COUNT)
            ],
            "region_markers": [
                resource_key(loaded, FILES, "ASEQ", number) for number in read_table(image, REGION_MARKERS_VA, REGION_COUNT)
            ],
            "word_list": resource_key(loaded, FILES, "TEXT", read_code_immediate(image, *WORD_LIST)),
        }
    }


def read_ui_strings(image, loaded):
    return {}


def read_levels(image, loaded):
    first_composition = read_code_immediate(image, *FIRST_COMPOSITION)
    first_text = read_code_immediate(image, *FIRST_TEXT)
    first_music = read_code_immediate(image, *FIRST_MUSIC)
    return [
        {
            "composition": resource_key(loaded, FILES, "COMB", first_composition + level),
            "text": resource_key(loaded, FILES, "TEXT", first_text + level),
            "section": level + 1,
            "music": resource_key(loaded, FILES, "WAVE", first_music + level),
        }
        for level in range(LEVEL_COUNT)
    ]


def read_reminders(image, loaded):
    count = read_table(image, REMINDER_COUNT_VA, 1, "i")[0]
    if count != REMINDER_COUNT:
        raise DataTableError(f"journal has {count} reminders instead of {REMINDER_COUNT}")
    pointers = read_pointers(image, REMINDERS_VA, REMINDER_COUNT + LEVEL_COUNT)
    shared = pointers[1:REMINDER_COUNT]
    return [
        [_lines(image, loaded, pointer) for pointer in (pointers[REMINDER_COUNT + level], *shared)]
        for level in range(LEVEL_COUNT)
    ]


def _lines(image, loaded, address):
    steps = speech_steps(loaded, FILES, read_word_list(image, address), {}, lip_sync=False)
    if any("sound" not in step for step in steps):
        raise DataTableError(f"journal list at 0x{address:08X} holds more than clips")
    return steps


def validate(tables, loaded):
    journal = tables["journal"]
    for index, level in enumerate(journal["levels"]):
        first_region = index * REGIONS_PER_LEVEL
        markers = journal["region_markers"][first_region : first_region + REGIONS_PER_LEVEL]
        _validate_board(index, level, first_region + 1, markers, loaded)
        _validate_text(index, level, loaded)
    for marker in journal["region_markers"]:
        cel_count = sequences.parse(loaded["resources"]["ASEQ"][marker])["cel_count"]
        if cel_count != 1:
            raise DataTableError(f"journal marker {marker} has {cel_count} cels instead of one")
    _validate_word_list(journal["word_list"], loaded)


def _validate_board(index, level, first_region, markers, loaded):
    rows = compositions.parse(loaded["resources"]["COMB"][level["composition"]])["rows"]
    shown = [row["number"] for row in rows if row["kind"] == compositions.SEQUENCE]
    for number in (*SINGLE_ROWS, *(int(marker.partition(":")[2]) for marker in markers)):
        if shown.count(number) != 1:
            raise DataTableError(f"journal level {index} has {shown.count(number)} rows of {number} instead of one")
    regions = {row["number"] for row in rows if row["kind"] == compositions.REGION} - {RECORDER_REGION}
    if regions != set(range(first_region, first_region + REGIONS_PER_LEVEL)):
        raise DataTableError(f"journal level {index} has the regions {sorted(regions)}")


def _validate_text(index, level, loaded):
    layout = texts.parse(loaded["resources"]["TEXT"][level["text"]])
    sections = [section for section in layout.get("sections", []) if section["section"][0] == level["section"]]
    if len(sections) != 1:
        raise DataTableError(f"journal level {index} has {len(sections)} sections {level['section']} instead of one")
    names = [command["command"] for command in sections[0]["commands"]]
    if [names.count(name) for name in ("text", "typing_area")] != [1, 1]:
        raise DataTableError(f"journal level {index} has the text commands {names}")


def _validate_word_list(key, loaded):
    layout = texts.parse(loaded["resources"]["TEXT"][key])
    if layout["shape"] != "lines":
        raise DataTableError("journal word list is not a list of lines")
    table = texts.word_list(layout["lines"])
    if len(table["phrases"]) != PHRASE_COUNT:
        raise DataTableError(f"journal word list opens with {len(table['phrases'])} phrases instead of {PHRASE_COUNT}")
    if len(table["entries"]) <= WORD_LIST_MINIMUM:
        raise DataTableError(f"journal word list has only {len(table['entries'])} entries")
