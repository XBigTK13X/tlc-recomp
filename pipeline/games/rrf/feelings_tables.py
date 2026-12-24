import itertools

from pipeline.games.rrf import animations, clip_tables, entries, table_readers
from pipeline.games.rrf.table_readers import COMPARE_EAX, PUSH_BYTE, DataTableError

PIERRE = "pierre"
RABBIT = "rabbit"
SINGER = "singer"
NOBODY = ""
SPEAKERS = {0x00441A44: PIERRE, 0x00441A48: RABBIT, 0x00441A4C: SINGER}
FEELING_COUNT = 7
FIGURE_COUNT = 3
FIGURE_SHEETS = ("4003", "4004", "4005")
FIRST_VISIT_VAS = (0x004017F0, 0x0040180F, 0x0040182E, 0x0040184D, 0x0040186C, 0x0040188B)
GREETING_START_VAS = (0x004018AF, 0x004018CE)
GREETINGS = (0x004018FC, (0x004018F2, *PUSH_BYTE))
GREETING_END_VA = 0x0040191C
RABBIT_HINTS = (0x00401F35, (0x00401F2B, *PUSH_BYTE))
SINGER_HINT_VA = 0x00401EFF
IDLE = (0x00401EC3, (0x00401EB9, *PUSH_BYTE))
FAREWELL_VAS = (0x00401E65, 0x00401E86)
QUESTION_OPENINGS = (0x0040175B, (0x00401744, *PUSH_BYTE))
SILENT_OPENING = (0x0040174E, *COMPARE_EAX)
QUESTION_REQUESTS = (0x00401786, (0x0040177C, *PUSH_BYTE))
ASK_AGAIN_VA = 0x00401DB7
NAMES_VA = 0x004016DE
DESCRIPTION_VAS = (0x0040171A, 0x00401709)
WRONG_OPENINGS = (0x00401A8C, (0x00401A80, *PUSH_BYTE))
WRONG_OPENING_DOUBLED = (0x00401A8A, bytes.fromhex("03c0"))
WRONG_DESCRIBES_VA = 0x00401ACB
WRONG_NAMES_VA = 0x00401AF8
RIGHT_VAS = ((0x00401A00, 0x00401A2B), (0x00401A4B, None))
PICK_COUNTS = {0x00401E4B: len(FAREWELL_VAS), 0x00401AB5: 2, 0x004019EA: len(RIGHT_VAS)}
LOAD_CLASS_TABLE = (bytes.fromhex("c745f8"), 4)
LOAD_CLASS_SIZE = (bytes.fromhex("c745fc"), 4)
CLASS_ROWS = (
    ((0x004015A1, *LOAD_CLASS_TABLE), (0x004015A8, *LOAD_CLASS_SIZE)),
    ((0x004015B1, *LOAD_CLASS_TABLE), (0x004015B8, *LOAD_CLASS_SIZE)),
)
CLASS_TWO_SOLVED = (0x0040158C, bytes.fromhex("803d8dce4300"), 1)
PAINT_OFFSETS = (0x00401B47, bytes.fromhex("8b0cd5"), 4)
PAINTING_SOUND_VA = 0x0040111C
VANISH_SOUND_VA = 0x0040112C
MUSIC = (0x00401148, (0x0040113E, *PUSH_BYTE))
CLIP_LISTS = ("question_requests", "names", "wrong_openings")
SINGLE_CLIPS = ("ask_again", "wrong_describes", "wrong_names")


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    def lines(addresses):
        return clip_tables.read_lines(image, SPEAKERS, addresses)

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    greeting_start = lines(GREETING_START_VAS)
    greeting_end = lines((GREETING_END_VA,))
    return {
        "first_visit": lines(FIRST_VISIT_VAS),
        "greetings": [
            [*greeting_start, line, *greeting_end]
            for line in clip_tables.read_spoken_run(image, SPEAKERS, GREETINGS)
        ],
        "first_visit_question": [],
        "hints": {
            RABBIT: unseen_variants(table_readers.read_voice_run(image, RABBIT_HINTS)),
            SINGER: [lines((SINGER_HINT_VA,))],
        },
        "idle": unseen_variants(table_readers.read_voice_run(image, IDLE)),
        "farewell": unseen_variants(key(address) for address in FAREWELL_VAS),
        "question_openings": read_question_openings(image),
        "question_requests": table_readers.read_voice_run(image, QUESTION_REQUESTS),
        "ask_again": key(ASK_AGAIN_VA),
        "names": table_readers.read_key_run(image, NAMES_VA, FEELING_COUNT),
        "descriptions": [table_readers.read_key_run(image, address, FEELING_COUNT) for address in DESCRIPTION_VAS],
        "wrong_openings": read_wrong_openings(image),
        "wrong_describes": key(WRONG_DESCRIBES_VA),
        "wrong_names": key(WRONG_NAMES_VA),
        "right": [
            {"before": key(before), "after": "" if after is None else key(after)} for before, after in RIGHT_VAS
        ],
        "classes": [read_class(image, *rows) for rows in CLASS_ROWS],
        "solved_for_class_two": table_readers.read_code_immediate(image, *CLASS_TWO_SOLVED),
        "paint_offsets": read_paint_offsets(image),
        "painting_sound": key(PAINTING_SOUND_VA),
        "vanish_sound": key(VANISH_SOUND_VA),
        "music": table_readers.read_voice_run(image, MUSIC),
    }


def unseen_variants(clips):
    return [[{"speaker": NOBODY, "clip": clip}] for clip in clips]


def read_question_openings(image):
    openings = table_readers.read_voice_run(image, QUESTION_OPENINGS)
    silent = table_readers.read_code_immediate(image, *SILENT_OPENING)
    if silent not in range(len(openings)):
        raise DataTableError(f"the silent opening {silent} is not one of {len(openings)}")
    openings[silent] = ""
    return openings


def read_wrong_openings(image):
    address, count = WRONG_OPENINGS
    table_readers.require_code(image, *WRONG_OPENING_DOUBLED)
    return table_readers.read_key_run(image, address, 2 * table_readers.read_code_immediate(image, *count))[::2]


def read_class(image, table_row, size_row):
    return table_readers.read_indexed_table(image, table_row, table_readers.read_code_immediate(image, *size_row))


def read_paint_offsets(image):
    numbers = table_readers.read_indexed_table(image, PAINT_OFFSETS, 2 * FIGURE_COUNT)
    return [list(point) for point in itertools.batched(numbers, 2)]


def speeches_of(table):
    return [
        table["first_visit"],
        *table["greetings"],
        *(variant for variants in table["hints"].values() for variant in variants),
        *table["idle"],
        *table["farewell"],
    ]


def answer_clips_of(table):
    clips = [clip for name in CLIP_LISTS for clip in table[name]]
    clips += [table[name] for name in SINGLE_CLIPS]
    clips += [clip for clip in table["question_openings"] if clip]
    clips += [clip for form in table["descriptions"] for clip in form]
    clips += [clip for variant in table["right"] for clip in variant.values() if clip]
    return clips


def resource_keys_of(table):
    clips = {line["clip"] for speech in speeches_of(table) for line in speech}
    return clip_tables.merge_kinds(
        {
            entries.ANIMATION: set(FIGURE_SHEETS),
            entries.SOUND: {table["painting_sound"], table["vanish_sound"], *table["music"]},
        },
        clip_tables.clip_kinds(clips.union(answer_clips_of(table))),
    )


def validate(table, resource_index):
    if sorted(itertools.chain(*table["classes"])) != list(range(FEELING_COUNT)):
        raise DataTableError(f"the classes {table['classes']} do not hold every feeling once")
    if min(len(feelings) for feelings in table["classes"]) < FIGURE_COUNT:
        raise DataTableError(f"a class of feelings does not fill {FIGURE_COUNT} figures")
    clips = answer_clips_of(table)
    if len(set(clips)) != len(clips):
        raise DataTableError("the questions and answers of the feelings share clips")
    for sheet in FIGURE_SHEETS:
        count = animations.frame_count(resource_index[entries.ANIMATION][sheet])
        if count != FEELING_COUNT:
            raise DataTableError(f"figure sheet {sheet} shows {count} feelings, expected {FEELING_COUNT}")
