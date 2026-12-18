from pipeline.games.rrk import table_readers
from pipeline.games.rrk.table_readers import DataTableError

CLOCK_LIBRARY = "Path1E"
STORY_VA = 0x004AB408
HOUR_VA = 0x004AB4C0
FEEDBACK_VA = 0x004AB4D0
FEEDBACK_SOUND_VA = 0x004AB518
STORY_ROWS = 20
CHOICES = 3
STORY_WIDTH = CHOICES * CHOICES
SET_COUNT = 15
FIRST_HOUR = 7
LAST_HOUR = 21

CELL_COUNT = 10
ROW_COUNT = 5
ROW_Y_VA = 0x004AA6A8
COLUMN_X_VAS = {
    "shapes_single": 0x004AA6D0,
    "shapes_back": 0x004AA6F8,
    "shapes_front": 0x004AA720,
    "objects_single": 0x004AA778,
    "objects_back": 0x004AA7A0,
    "objects_front": 0x004AA7C8,
    "numbers_single": 0x004AA890,
    "numbers_tens": 0x004AA8B8,
    "numbers_ones": 0x004AA8E0,
    "letters": 0x004AA930,
    "words": 0x004AAAF8,
}
OFFSET_TABLES = {
    "shapes": {"x": (0x004AA748, 6), "y": (0x004AA760, 6)},
    "letters": {"x": (0x004AA958, 52), "y": (0x004AAA28, 52)},
    "words": {"x": (0x004AAB20, 26), "y": (0x004AAB88, 26)},
    "numbers": {"x": (0x004AA908, 10)},
    "objects": {"x": (0x004AA7F0, 20), "y": (0x004AA840, 20)},
}
OBJECT_REMAP_VA = 0x004AAD90
OBJECT_COUNT = 20
STRING_VAS = {"lowercase_set": 0x004AACC0, "lookalike_pairs": 0x004AACD0, "pair_case_set": 0x004AACE8}
LOWERCASE_COUNT = 11
LOOKALIKE_LENGTH = 18
PAIR_CASE_COUNT = 14
NUMBER_TABLES = {"reversible_numbers": (0x004AAD60, 12), "excluded_numbers": (0x004AAD78, 9)}


def read_tables(image, loaded):
    return {"camp_clock": read_camp_clock(image, loaded), "canoe_match": read_canoe_match(image)}


def read_ui_strings(image):
    return {}


def read_camp_clock(image, loaded):
    stories = table_readers.read_int_table(image, STORY_VA, STORY_ROWS * STORY_WIDTH, "B")
    feedback = table_readers.read_int_table(image, FEEDBACK_VA, SET_COUNT * 2, "b")
    clips = [
        table_readers.named_key(image, loaded, CLOCK_LIBRARY, FEEDBACK_SOUND_VA, number) for number in feedback
    ]
    return {
        "stories": [stories[start : start + STORY_WIDTH] for start in range(0, len(stories), STORY_WIDTH)],
        "hours": table_readers.read_int_table(image, HOUR_VA, SET_COUNT + 1, "b"),
        "right_clips": clips[0::2],
        "wrong_clips": clips[1::2],
    }


def read_canoe_match(image):
    table = {
        "row_y": table_readers.read_u32_table(image, ROW_Y_VA, CELL_COUNT),
        "column_x": {
            name: table_readers.read_u32_table(image, address, CELL_COUNT) for name, address in COLUMN_X_VAS.items()
        },
        "offsets": {
            category: {
                axis: table_readers.read_u32_table(image, address, count) for axis, (address, count) in axes.items()
            }
            for category, axes in OFFSET_TABLES.items()
        },
        "object_remap": table_readers.read_u32_table(image, OBJECT_REMAP_VA, OBJECT_COUNT),
    }
    table.update({name: table_readers.read_string(image, address) for name, address in STRING_VAS.items()})
    for name, (address, count) in NUMBER_TABLES.items():
        table[name] = table_readers.read_int_table(image, address, count, "h")
    return table


def resource_keys_of(tables):
    clock = tables["camp_clock"]
    return {"SND": set(clock["right_clips"]) | set(clock["wrong_clips"])}


def validate(tables, loaded):
    validate_camp_clock(tables["camp_clock"])
    validate_canoe_match(tables["canoe_match"])


def require(condition, message):
    if not condition:
        raise DataTableError(message)


def validate_camp_clock(clock):
    hours = clock["hours"][1:]
    require(hours == sorted(hours), "camp_clock hours fall between sets")
    require(FIRST_HOUR <= hours[0] and hours[-1] <= LAST_HOUR, "camp_clock hours outside the camp day")
    answers = set()
    for row in clock["stories"]:
        require(all(1 <= number <= SET_COUNT for number in row), "camp_clock story names an unknown set")
        triples = [row[start : start + CHOICES] for start in range(0, STORY_WIDTH, CHOICES)]
        for numbers in [*triples, [triple[0] for triple in triples]]:
            require(len({clock["hours"][number] for number in numbers}) == CHOICES, "camp_clock hours repeat")
        answers.update(triple[0] for triple in triples)
    require(len(answers) == SET_COUNT, "camp_clock has a set that is never an answer")


def validate_canoe_match(canoe):
    rows = canoe["row_y"]
    require(rows[:ROW_COUNT] == rows[ROW_COUNT:], "canoe_match columns have different rows")
    require(rows[:ROW_COUNT] == sorted(set(rows)), "canoe_match rows do not descend the screen")
    for name, values in canoe["column_x"].items():
        first, second = values[0], values[ROW_COUNT]
        require(
            values == [first] * ROW_COUNT + [second] * ROW_COUNT and first < second,
            f"canoe_match {name} is not two columns",
        )
    require(sorted(canoe["object_remap"]) == list(range(OBJECT_COUNT)), "canoe_match object_remap is not a reordering")
    require_letters(canoe["lowercase_set"], LOWERCASE_COUNT, str.islower, "lowercase_set")
    require_letters(canoe["pair_case_set"], PAIR_CASE_COUNT, str.isupper, "pair_case_set")
    pairs = canoe["lookalike_pairs"]
    require(
        len(pairs) == LOOKALIKE_LENGTH
        and pairs.isalpha()
        and pairs.islower()
        and all(pairs[start] != pairs[start + 1] for start in range(0, len(pairs), 2)),
        "canoe_match lookalike_pairs is malformed",
    )
    reversible = set(canoe["reversible_numbers"])
    require(
        len(reversible) == len(canoe["reversible_numbers"])
        and all(10 <= number <= 99 and int(str(number)[::-1]) in reversible for number in reversible),
        "canoe_match reversible_numbers is not closed under reversal",
    )
    excluded = canoe["excluded_numbers"]
    require(
        len(set(excluded)) == len(excluded) and all(51 <= number <= 99 for number in excluded),
        "canoe_match excluded_numbers is out of range",
    )


def require_letters(letters, count, has_case, name):
    require(
        len(letters) == len(set(letters)) == count and letters.isalpha() and has_case(letters),
        f"canoe_match {name} is malformed",
    )
