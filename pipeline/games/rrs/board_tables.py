from pipeline.games.rrs import compositions, sequences, texts
from pipeline.games.rrs.table_readers import (
    MOVE_BX,
    PUSH_BYTE,
    PUSH_DWORD,
    CODE_SECTION,
    DataTableError,
    find_key,
    read_code_immediate,
    read_counted_words,
    read_numbers,
    read_pointers,
    read_word_list,
    require_section,
    resource_key,
    sound_keys,
    speech_steps,
)

ACTIVITY_COUNT = 12
RANK_COUNT = 6

PROGRESS_FILES = ("PROGRESS",)
PROGRESS_COMPOSITION = (0x00437EF3, bytes.fromhex("81c6"), 4)
PROGRESS_LOW_SCORE_CHOICE = (0x00437ED9, bytes.fromhex("be"), 4)
PROGRESS_MUSIC = (0x004383CF, bytes.fromhex("05"), 4)
PROGRESS_COUNTING_SOUND = (0x004381F0, *PUSH_DWORD)
PROGRESS_COUNT_STEP = (0x00437C17, bytes.fromhex("ba"), 4)
PROGRESS_FIRST_VISIT_VA = 0x0048575E
PROGRESS_NEW_RANK_VA = 0x0048578C
PROGRESS_NEW_STAGE_VA = 0x004857BC
PROGRESS_LINES = {
    "rank_name": (0x004385F0, 0x004385EA, "rank"),
    "points_heading": (0x004386D9, 0x004386D3, None),
    "points_earned": (0x004387AB, 0x004387A5, "points_earned"),
    "activity_points_label": (0x0043886F, 0x00438869, None),
    "activity_points": (0x0043896F, 0x00438969, "activity_points"),
    "bonus_points_label": (0x00438A7C, 0x00438A76, None),
    "bonus_points": (0x00438B6D, 0x00438B67, "bonus_points"),
}
RANKS_TEXT = "BEZEL:25000"
LABEL_NAMES = ("points_heading", "points_earned", "activity_points_label", "bonus_points_label")
RETAIL_NUMBER = "%ld"

BEZEL_COMPOSITION = 26000
BEZEL_CONTROLS = (
    ("activity_points", 1),
    ("total_points", 1),
    ("rank", 1),
    ("quit", 1),
    ("options", 1),
    ("activities_finished", 13),
    ("stages_reached", 13),
)
BEZEL_POINTS_SOUND = (0x004370C2, bytes.fromhex("66c70500014900"), 2)
BEZEL_NO_ACTIVITIES_VA = 0x00485162
BEZEL_ABOUT_ACTIVITIES_VA = 0x00485158
BEZEL_ACTIVITY_COUNTS_VA = 0x00485168
BEZEL_ABOUT_STAGES_VA = 0x004851DC
BEZEL_STAGE_COUNTS_VA = 0x004851E0
BEZEL_COUNT_LISTS = 13

OPTIONS_COMPOSITION = (0x00439F39, *PUSH_DWORD)
OPTIONS_TEXT = (0x0043A2D9, *PUSH_DWORD)
OPTIONS_GREETING_VA = 0x00485F30
OPTIONS_FIRST_CONTROL = (0x0043ADEA, bytes.fromhex("05"), 4)
OPTIONS_LAST_CONTROL = (0x0043ADEF, bytes.fromhex("83f8"), 1)
OPTIONS_CONTROL_CASES_VA = 0x0043AE05
OPTIONS_CASE_ADDRESSES_VA = 0x0043AE25
OPTIONS_CASE_COUNT = 15
OPTIONS_NO_ACTION_VA = 0x0043B064
OPTIONS_ACTIONS = {
    0x0043AE66: "first_page_or_close_help",
    0x0043AEB9: "second_chapter",
    0x0043AE91: "third_chapter",
    0x0043AED5: "fourth_chapter",
    0x0043AF25: "previous_page",
    0x0043AF09: "next_page",
    0x0043AF60: "help",
    0x0043AF41: "picture",
    0x0043B041: "slides",
    0x0043AF7F: "change_player",
    0x0043AFF5: "music",
    0x0043B019: "quit",
    0x0043B025: "close",
}
OPTIONS_SOUNDS = {
    "help": (0x0043AF66, *PUSH_DWORD),
    "picture": (0x0043AF47, *PUSH_DWORD),
    "slides": (0x0043B047, *PUSH_DWORD),
    "change_player": (0x0043AFDE, *PUSH_DWORD),
    "close": (0x0043B02B, *PUSH_DWORD),
}
OPTIONS_MUSIC_WAS_ON_SOUND = (0x0043AFFB, *MOVE_BX)
OPTIONS_PICTURE = (0x0043A906, *PUSH_DWORD)
OPTIONS_FIRST_SLIDE = (0x0043B054, bytes.fromhex("66c783d8000000"), 2)
OPTIONS_SLIDE_TICKS = (0x0043AB46, *PUSH_DWORD)
SLIDE_LIMIT = 40

QUIT_COMPOSITION = (0x004395A7, *PUSH_DWORD)
QUIT_OPEN_SOUND = (0x00439556, *PUSH_DWORD)
QUIT_YES_SOUND = (0x004398CF, *PUSH_DWORD)


def read_tables(image, loaded):
    return {
        "progress": read_progress(image, loaded),
        "bezel": read_bezel(image, loaded),
        "options": read_options(image, loaded),
        "quit_question": read_quit_question(image, loaded),
    }


def read_ranks_and_labels(loaded):
    record = texts.parse(loaded["resources"]["TEXT"][RANKS_TEXT])
    return texts.ranks_and_labels(record["lines"])


def read_ui_strings(image, loaded):
    record = read_ranks_and_labels(loaded)
    labels = record["labels"]
    if len(labels) != len(LABEL_NAMES):
        raise DataTableError(f"{RANKS_TEXT}: {len(labels)} labels")
    strings = {f"rank_{index}": rank["name"] for index, rank in enumerate(record["ranks"])}
    strings.update({f"progress_{name}": label for name, label in zip(LABEL_NAMES, labels, strict=True)})
    counts = [label.count(RETAIL_NUMBER) for label in labels]
    if counts != [0, 2, 0, 0]:
        raise DataTableError(f"{RANKS_TEXT}: labels hold {counts} numbers")
    strings["progress_points_earned"] = strings["progress_points_earned"].replace(RETAIL_NUMBER, "%d")
    return strings


def read_progress(image, loaded):
    first_composition = read_code_immediate(image, *PROGRESS_COMPOSITION)
    low_score_choice = read_code_immediate(image, *PROGRESS_LOW_SCORE_CHOICE)
    first_music = read_code_immediate(image, *PROGRESS_MUSIC)

    def composition(choice):
        return resource_key(loaded, PROGRESS_FILES, "COMB", first_composition + choice)

    def speech(address):
        return speech_steps(loaded, PROGRESS_FILES, read_word_list(image, address), {}, lip_sync=False)

    return {
        "compositions": [composition(choice) for choice in range(low_score_choice)],
        "low_score": {"composition": composition(low_score_choice)},
        "music_by_rank": {"sounds": sound_keys(loaded, PROGRESS_FILES, range(first_music, first_music + RANK_COUNT))},
        "counting": {
            "sound": resource_key(loaded, PROGRESS_FILES, "WAVE", read_code_immediate(image, *PROGRESS_COUNTING_SOUND)),
            "step": read_code_immediate(image, *PROGRESS_COUNT_STEP),
        },
        "rank_limits": [rank["limit"] for rank in read_ranks_and_labels(loaded)["ranks"]],
        "lines": read_progress_lines(image),
        "first_visit": speech(PROGRESS_FIRST_VISIT_VA),
        "new_rank": [speech(address) for address in read_pointers(image, PROGRESS_NEW_RANK_VA, RANK_COUNT)],
        "new_stage": [speech(address) for address in read_pointers(image, PROGRESS_NEW_STAGE_VA, RANK_COUNT)],
    }


def read_progress_lines(image):
    lines = {}
    for name, (left_address, width_address, field) in PROGRESS_LINES.items():
        line = {
            "left": read_code_immediate(image, left_address, *PUSH_DWORD),
            "width": read_code_immediate(image, width_address, *PUSH_DWORD),
        }
        if field:
            line["saved_field"] = field
        lines[name] = line
    return lines


def read_bezel(image, loaded):
    key = resource_key(loaded, (), "COMB", BEZEL_COMPOSITION)

    def choices(address):
        return {"sounds": sound_keys(loaded, (), read_counted_words(image, address))}

    return {
        "composition": key,
        "control_rows": read_bezel_rows(loaded, key),
        "points": {"sound": resource_key(loaded, (), "WAVE", read_code_immediate(image, *BEZEL_POINTS_SOUND))},
        "no_activities": choices(BEZEL_NO_ACTIVITIES_VA),
        "about_activities": choices(BEZEL_ABOUT_ACTIVITIES_VA),
        "activity_counts": [
            choices(address) for address in read_pointers(image, BEZEL_ACTIVITY_COUNTS_VA, BEZEL_COUNT_LISTS)
        ],
        "about_stages": choices(BEZEL_ABOUT_STAGES_VA),
        "stage_counts": [
            choices(address) for address in read_pointers(image, BEZEL_STAGE_COUNTS_VA, BEZEL_COUNT_LISTS)
        ],
    }


def read_bezel_rows(loaded, key):
    placed = compositions.parse(loaded["resources"]["COMB"][key])["rows"]
    if len(placed) != sum(count for _, count in BEZEL_CONTROLS):
        raise DataTableError(f"{key}: {len(placed)} rows")
    rows = {}
    start = 0
    for name, count in BEZEL_CONTROLS:
        if len({row["number"] for row in placed[start : start + count]}) != 1:
            raise DataTableError(f"{key}: the rows of {name} hold different sequences")
        rows[name] = list(range(start, start + count))
        start += count
    return rows


def read_options(image, loaded):
    def sound(site):
        return {"sound": resource_key(loaded, (), "WAVE", read_code_immediate(image, *site))}

    was_on = read_code_immediate(image, *OPTIONS_MUSIC_WAS_ON_SOUND)
    return {
        "composition": resource_key(loaded, (), "COMB", read_code_immediate(image, *OPTIONS_COMPOSITION)),
        "text": resource_key(loaded, (), "TEXT", read_code_immediate(image, *OPTIONS_TEXT)),
        "greeting": {"sounds": sound_keys(loaded, (), read_counted_words(image, OPTIONS_GREETING_VA))},
        "controls": read_option_controls(image, loaded),
        "action_sounds": {name: sound(site) for name, site in OPTIONS_SOUNDS.items()},
        "music_turned_off": {"sound": resource_key(loaded, (), "WAVE", was_on)},
        "music_turned_on": {"sound": resource_key(loaded, (), "WAVE", was_on - 1)},
        "picture": resource_key(loaded, (), "ASEQ", read_code_immediate(image, *OPTIONS_PICTURE)),
        "slides": {
            "sequences": read_slides(loaded, read_code_immediate(image, *OPTIONS_FIRST_SLIDE)),
            "ticks": read_code_immediate(image, *OPTIONS_SLIDE_TICKS),
        },
    }


def read_option_controls(image, loaded):
    first_control = -read_code_immediate(image, *OPTIONS_FIRST_CONTROL)
    control_count = read_code_immediate(image, *OPTIONS_LAST_CONTROL) + 1
    require_section(image, OPTIONS_CONTROL_CASES_VA, CODE_SECTION)
    cases = image.read_bytes(OPTIONS_CONTROL_CASES_VA, control_count)
    addresses = image.read_u32_array(OPTIONS_CASE_ADDRESSES_VA, OPTIONS_CASE_COUNT)
    if max(cases) >= OPTIONS_CASE_COUNT:
        raise DataTableError(f"an options control uses case {max(cases)}")
    controls = []
    for offset, case in enumerate(cases):
        address = addresses[case]
        if address == OPTIONS_NO_ACTION_VA:
            continue
        if address not in OPTIONS_ACTIONS:
            raise DataTableError(f"options case {case} leads to 0x{address:08X}")
        key = resource_key(loaded, (), "ASEQ", first_control + offset)
        controls.append({"sequence": key, "action": OPTIONS_ACTIONS[address]})
    return controls


def read_slides(loaded, first_number):
    slides = []
    for number in range(first_number, first_number + SLIDE_LIMIT):
        key = find_key(loaded, (), "ASEQ", number)
        if key is None:
            raise DataTableError(f"slide {number} is missing and no slide before it is the last")
        slides.append(key)
        if sequences.parse(loaded["resources"]["ASEQ"][key])["tracks"][0][0]["code"] < 0:
            return slides
    raise DataTableError("the slides have no last one")


def read_quit_question(image, loaded):
    return {
        "composition": resource_key(loaded, (), "COMB", read_code_immediate(image, *QUIT_COMPOSITION)),
        "opened": {"sound": resource_key(loaded, (), "WAVE", read_code_immediate(image, *QUIT_OPEN_SOUND))},
        "confirmed": {"sound": resource_key(loaded, (), "WAVE", read_code_immediate(image, *QUIT_YES_SOUND))},
    }


def validate(tables, loaded):
    limits = tables["progress"]["rank_limits"]
    if limits != sorted(set(limits)) or len(limits) != RANK_COUNT:
        raise DataTableError(f"rank limits are {limits}")
    actions = [control["action"] for control in tables["options"]["controls"]]
    if sorted(actions) != sorted(OPTIONS_ACTIONS.values()):
        raise DataTableError(f"the options board has the actions {actions}")
    placed = compositions.parse(loaded["resources"]["COMB"][tables["options"]["composition"]])["rows"]
    placed_numbers = {row["number"] for row in placed}
    for control in tables["options"]["controls"]:
        if int(control["sequence"].partition(":")[2]) not in placed_numbers:
            raise DataTableError(f"options control {control['sequence']} is not on the board")
