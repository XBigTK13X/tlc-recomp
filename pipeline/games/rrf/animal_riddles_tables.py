import itertools

from pipeline.games.rrf import animations, clip_tables, entries, table_readers, texts
from pipeline.games.rrf.table_readers import ADD_EAX, PUSH_BYTE, PUSH_DWORD, DataTableError

LEVELS = (1, 2, 3)
THROW_STEP_COUNT = 5
NO_ANIMAL = -1
RIGHT_ON_BOARD = 4
WRONG_ON_BOARD = 3
ANIMAL_SHEET = "3507"
LOAD_POINT_X = (bytes.fromhex("8b14c5"), 4)
LINE_THROW = (0x0040B9D0, *LOAD_POINT_X)
LOG_THROW = (0x0040B9B0, *LOAD_POINT_X)
FIRST_VISIT_VAS = (0x0040B040, 0x0040B05B, 0x0040B07A, 0x0040B095)
VOICE_VAS = (0x0040B05B, 0x0040B095)
BUTTON_HELP_ROWS = ((0x0040B0B4, 0x0040C04D), (0x0040B0E6, 0x0040C07F))
GREETING_VA = 0x0040B107
RIDDLE_OPENERS = (0x0040AEA0, (0x0040AE96, *PUSH_BYTE))
CLUE_ROWS = (
    (0x0040AEC5, *ADD_EAX),
    (0x0040AF13, *clip_tables.ADD_EDX),
    (0x0040B3D1, *ADD_EAX),
    (0x0040B41F, *clip_tables.ADD_EDX),
)
CLUE_JOINT_VAS = (0x0040AEEE, 0x0040B3FA)
FOUND_VA = 0x0040BA7A
ANIMAL_BASE = (0x0040BAA0, *ADD_EAX)
IDLE_VAS = (0x0040BFA1, 0x0040BFE1, 0x0040C002)
PRAISE = (0x0040B33F, (0x0040B335, *PUSH_BYTE))
SUMMARY_OPENERS = (0x0040B38D, (0x0040B383, *PUSH_BYTE))
REWARD_END_BASE = (0x0040B474, *clip_tables.LOAD_EAX_FROM_EBX)
REWARD_END_COUNT = (0x0040B439, *PUSH_BYTE)
GESTURE_VAS = {
    "lever": (0x0040BAC2,),
    "out": (0x0040B35F, 0x0040B455, 0x0040BF82),
    "back": (0x0040B3AD, 0x0040B499, 0x0040BFC0),
}
CLIP_LISTS = (
    "first_visit",
    "voice_clips",
    "button_help",
    "riddle_openers",
    "idle",
    "praise",
    "summary_openers",
    "reward_ends",
)


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    def shared_key(addresses):
        return str(table_readers.read_shared_immediate(image, [(address, *PUSH_DWORD) for address in addresses]))

    reward_end_count = table_readers.read_code_immediate(image, *REWARD_END_COUNT)
    return {
        "levels": read_levels(resource_index[entries.TEXT]),
        "line_throw": read_throw(image, LINE_THROW),
        "log_throw": read_throw(image, LOG_THROW),
        "first_visit": [key(address) for address in FIRST_VISIT_VAS],
        "voice_clips": [key(address) for address in VOICE_VAS],
        "button_help": [shared_key(addresses) for addresses in BUTTON_HELP_ROWS],
        "greeting": key(GREETING_VA),
        "riddle_openers": table_readers.read_voice_run(image, RIDDLE_OPENERS),
        "clue_base": table_readers.read_shared_immediate(image, CLUE_ROWS),
        "clue_joint": shared_key(CLUE_JOINT_VAS),
        "found": key(FOUND_VA),
        "animal_base": table_readers.read_code_immediate(image, *ANIMAL_BASE),
        "idle": [key(address) for address in IDLE_VAS],
        "praise": table_readers.read_voice_run(image, PRAISE),
        "summary_openers": table_readers.read_voice_run(image, SUMMARY_OPENERS),
        "reward_ends": table_readers.key_run(
            table_readers.read_code_immediate(image, *REWARD_END_BASE), reward_end_count
        ),
        "gestures": {name: shared_key(addresses) for name, addresses in GESTURE_VAS.items()},
    }


def read_throw(image, row):
    numbers = table_readers.read_indexed_table(image, row, 2 * THROW_STEP_COUNT)
    return [list(step) for step in itertools.batched(numbers, 2)]


def read_levels(payloads):
    riddles = texts.read_riddles(*(payloads[str(resource_id)] for resource_id in texts.RIDDLE_IDS))
    if tuple(sorted(riddles)) != LEVELS:
        raise DataTableError(f"the animal riddles have levels {sorted(riddles)}")
    return [[read_riddle(riddle) for riddle in riddles[level]] for level in LEVELS]


def read_riddle(riddle):
    return {
        "clues": [clue for clue in riddle.clues if clue is not None],
        "text": riddle.text,
        "right": animals_of(riddle.right),
        "wrong": animals_of(riddle.wrong),
    }


def animals_of(names):
    return [NO_ANIMAL if animal is None else animal for animal in names]


def riddles_of(table):
    return list(itertools.chain(*table["levels"]))


def dealt_animals(riddle):
    return set(riddle["right"]) - {NO_ANIMAL}, set(riddle["wrong"]) - {NO_ANIMAL}


def clips_of(table):
    clips = {clip for name in CLIP_LISTS for clip in table[name]}
    clips |= {table["greeting"], table["clue_joint"], table["found"], *table["gestures"].values()}
    for riddle in riddles_of(table):
        clips.update(str(table["clue_base"] + clue) for clue in riddle["clues"])
        clips.update(str(table["animal_base"] + animal) for animal in set.union(*dealt_animals(riddle)))
    return clips


def resource_keys_of(table):
    return clip_tables.merge_kinds({entries.ANIMATION: {ANIMAL_SHEET}}, clip_tables.clip_kinds(clips_of(table)))


def validate(table, resource_index):
    animal_count = animations.frame_count(resource_index[entries.ANIMATION][ANIMAL_SHEET])
    for riddle in riddles_of(table):
        right, wrong = dealt_animals(riddle)
        if right & wrong:
            raise DataTableError(f"the animals {sorted(right & wrong)} are both right and wrong")
        if len(right) < RIGHT_ON_BOARD or len(wrong) < WRONG_ON_BOARD:
            raise DataTableError(f"{len(right)} right and {len(wrong)} wrong animals do not fill the board")
        if max(right | wrong) >= animal_count:
            raise DataTableError(f"animal {max(right | wrong)} has no picture")
        if not riddle["clues"] or min(riddle["clues"]) < 0:
            raise DataTableError(f"a riddle has the clues {riddle['clues']}")
