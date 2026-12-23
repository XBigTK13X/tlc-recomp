import itertools

from pipeline.games.rrf import clip_tables, table_readers
from pipeline.games.rrf.table_readers import ADD_EAX, PUSH_BYTE, DataTableError

KIND_COUNT = 6
REWARD_COUNT = 8
COLOR_COUNT = 4
OPENER_COUNT = 2
QUESTION_PAIR_COUNT = 2
LARGEST_NUMBER = 19
OWN_PLACE = -1
LOAD_ECX_BY_EDX = (bytes.fromhex("8b0c95"), 4)
LOAD_EDX_BY_EAX = (bytes.fromhex("8b1485"), 4)
LOAD_EDI = (bytes.fromhex("bf"), 4)
PICK_COUNTS = {
    0x00412A49: KIND_COUNT,
    0x00412A72: REWARD_COUNT,
    0x00412AB1: COLOR_COUNT,
    0x00413774: QUESTION_PAIR_COUNT,
}
KIND_NAMES = (0x0041358C, *clip_tables.PUSH_INDEXED_EAX)
KIND_RINGS = (0x00412F16, *LOAD_ECX_BY_EDX)
REWARD_ROWS = {
    "cub": ((0x00414036, *LOAD_ECX_BY_EDX), (0x0041403D, *clip_tables.ADD_ECX)),
    "rabbit": ((0x004140B3, *LOAD_EDX_BY_EAX), (0x004140BA, *clip_tables.ADD_EDX)),
}
ROLL_IN = ((0x004132A3, *LOAD_ECX_BY_EDX), (0x00413248, bytes.fromhex("833d9c264400"), 1))
ROLL_OUT = ((0x00413B5A, *LOAD_ECX_BY_EDX), (0x00413AFF, bytes.fromhex("833db0264400"), 1))
PLACE_ROWS = {2: (0x00412D98, *LOAD_EDI), 3: (0x00412D9F, *LOAD_EDI)}
ANSWER_INDEX = 3
FIRST_VISIT_VAS = (0x0041391B, 0x0041393A, 0x00413959)
GREETINGS = (0x00413989, (0x0041397F, *PUSH_BYTE))
GREETING_END_VA = 0x004139A9
NEW_STORY = (0x0041388E, (0x00413884, *PUSH_BYTE))
HELP_VA = 0x004144A9
PRAISE = (0x0041413F, (0x00414135, *PUSH_BYTE))
BETWEEN = (0x00414749, (0x0041473F, *PUSH_BYTE))
CUB_NUMBER_ROWS = (
    (0x0041353C, *clip_tables.ADD_EDX),
    (0x00413666, *ADD_EAX),
    (0x004136E2, *clip_tables.ADD_ECX),
)
PAPA_NUMBER_ROWS = (
    (0x00414110, *ADD_EAX),
    (0x00414201, *clip_tables.ADD_EDX),
    (0x00414249, *clip_tables.ADD_ECX),
)
COLOR_ROWS = (
    (0x0041355C, *clip_tables.ADD_ECX),
    (0x0041374F, *clip_tables.ADD_EDX),
    (0x004137D7, *clip_tables.ADD_EDX),
)
ADD_OPENERS_VA = 0x0041350E
ADD_QUESTIONS = (0x004135E4, (0x004135DA, *PUSH_BYTE))
ADD_CLOSE_VA = 0x00413617
TAKE_OPENER_VA = 0x0041363B
AFTER_START_VAS = (0x0041369F, 0x004136B6)
AFTER_TAKEN_VA = 0x004136FB
BEFORE_COLOR_VA = 0x00413732
TAKE_QUESTION_ROWS = ((0x004137A1, *clip_tables.LOAD_EAX_FROM_EBX), (0x00413828, *clip_tables.ADD_EBX))
TAKE_CLOSE_VA = 0x00413845
GESTURE_VAS = {"open": (0x004135BE, 0x0041378A, 0x00413811), "close": (0x004135FC, 0x004137BA, 0x0041385C)}
WRONG_VAS = {"took_away": 0x00414189, "added": 0x004141CA, "too_high": 0x00414222, "too_low": 0x0041426A}


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    def keys(addresses):
        return [key(address) for address in addresses]

    def shared(rows):
        return table_readers.read_shared_immediate(image, rows)

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    two_places, three_places, answer_place = read_places(image)
    question_bases = [table_readers.read_code_immediate(image, *row) for row in TAKE_QUESTION_ROWS]
    return {
        "kinds": read_kinds(image),
        "rewards": read_rewards(image),
        "roll_in_edges": read_edges(image, *ROLL_IN),
        "roll_out_edges": read_edges(image, *ROLL_OUT),
        "two_places": two_places,
        "three_places": three_places,
        "answer_place": answer_place,
        "first_visit": keys(FIRST_VISIT_VAS),
        "greetings": table_readers.read_voice_run(image, GREETINGS),
        "greeting_end": key(GREETING_END_VA),
        "new_story": table_readers.read_voice_run(image, NEW_STORY),
        "help": key(HELP_VA),
        "praise": table_readers.read_voice_run(image, PRAISE),
        "between": table_readers.read_voice_run(image, BETWEEN),
        "cub_numbers": shared(CUB_NUMBER_ROWS),
        "papa_numbers": shared(PAPA_NUMBER_ROWS),
        "colors": table_readers.key_run(shared(COLOR_ROWS), COLOR_COUNT),
        "add": {
            "openers": table_readers.read_key_run(image, ADD_OPENERS_VA, OPENER_COUNT),
            "questions": table_readers.read_voice_run(image, ADD_QUESTIONS),
            "close": key(ADD_CLOSE_VA),
        },
        "take": {
            "opener": key(TAKE_OPENER_VA),
            "after_start": keys(AFTER_START_VAS),
            "after_taken": key(AFTER_TAKEN_VA),
            "before_color": key(BEFORE_COLOR_VA),
            "questions": [
                [str(base + len(question_bases) * pair) for base in question_bases] for pair in range(QUESTION_PAIR_COUNT)
            ],
            "close": key(TAKE_CLOSE_VA),
        },
        "gestures": {
            name: str(shared([(address, *table_readers.PUSH_DWORD) for address in addresses]))
            for name, addresses in GESTURE_VAS.items()
        },
        "wrong": {name: key(address) for name, address in WRONG_VAS.items()},
    }


def read_kinds(image):
    names = itertools.batched(table_readers.read_indexed_table(image, KIND_NAMES, 2 * KIND_COUNT), 2)
    rings = table_readers.read_indexed_table(image, KIND_RINGS, KIND_COUNT)
    return [
        {"singular": str(singular), "plural": str(plural), "ring": ring}
        for (singular, plural), ring in zip(names, rings, strict=True)
    ]


def read_rewards(image):
    clips = {}
    for speaker, (offsets, base) in REWARD_ROWS.items():
        first_clip = table_readers.read_code_immediate(image, *base)
        clips[speaker] = [str(first_clip + offset) for offset in table_readers.read_indexed_table(image, offsets, REWARD_COUNT)]
    return [dict(zip(clips, pair)) for pair in zip(*clips.values(), strict=True)]


def read_edges(image, table, count):
    return table_readers.read_indexed_table(image, table, table_readers.read_code_immediate(image, *count))


def read_places(image):
    amounts = []
    answers = set()
    for amount_count, row in PLACE_ROWS.items():
        values = table_readers.read_indexed_table(image, row, ANSWER_INDEX + 1)
        amounts.append(values[:amount_count])
        answers.add(values[ANSWER_INDEX])
    if len(answers) != 1:
        raise DataTableError(f"the answer stands at {sorted(answers)}")
    return *amounts, answers.pop()


def clips_of(table):
    add = table["add"]
    take = table["take"]
    clips = {clip for kind in table["kinds"] for clip in (kind["singular"], kind["plural"])}
    clips.update(clip for reward in table["rewards"] for clip in reward.values())
    for name in ("first_visit", "greetings", "new_story", "praise", "between", "colors"):
        clips.update(table[name])
    for name in ("cub_numbers", "papa_numbers"):
        clips.update(table_readers.key_run(table[name] + 1, LARGEST_NUMBER))
    clips |= {table["greeting_end"], table["help"], *add["openers"], *add["questions"], add["close"]}
    clips |= {take[name] for name in ("opener", "after_taken", "before_color", "close")}
    clips |= {*take["after_start"], *itertools.chain(*take["questions"])}
    return clips | {*table["gestures"].values(), *table["wrong"].values()}


def resource_keys_of(table):
    return clip_tables.clip_kinds(clips_of(table))


def validate(table, resource_index):
    rings = sorted(kind["ring"] for kind in table["kinds"])
    if rings != list(range(KIND_COUNT)):
        raise DataTableError(f"the things have the rings {rings}")
    roll_in = [edge for edge in table["roll_in_edges"] if edge]
    if roll_in[-1:] != [OWN_PLACE] or roll_in[:-1] != sorted(set(roll_in[:-1])):
        raise DataTableError("the board does not roll in to its own place")
    roll_out = [edge for edge in table["roll_out_edges"] if edge]
    if roll_out != sorted(set(roll_out), reverse=True):
        raise DataTableError("the board does not roll out in one direction")
