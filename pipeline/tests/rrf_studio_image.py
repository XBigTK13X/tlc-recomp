import struct

from pipeline.games.rrf import (
    clip_tables,
    entries,
    feelings_tables,
    missing_notes_tables,
    picture_painting_tables,
    studio_tables,
    table_readers,
    texts,
)
from pipeline.tests.rrf_treehouse_image import write_pick_counts, write_spoken, write_spoken_lines, write_table
from pipeline.tests.rrf_workshop_image import write_run_lines
from pipeline.tests.test_rrf_texts import joined

TABLE_START = 0x0043F800
CLASSES = [[0, 2, 4, 6], [1, 3, 5]]
PAINT_OFFSETS = [1, 2, 30, -4, 50, -6]
SILENT_OPENING = 1
CASE_TABLE = 0x00404F80
PHRASE_TEXTS = ("C-D-E", "C2-B-A-G", "F-F-E", "C-G-C2")
PHRASES = [[0, 1, 2], [7, 6, 5, 4], [3, 3, 2], [0, 4, 7]]


def write_studio(image):
    module = studio_tables
    pierre, rabbit = module.SPEAKERS
    main_queue, side_queue = module.QUEUES
    image.write_key(module.MUSIC_VA)
    write_pick_counts(image, module.PICK_COUNTS)
    pierre_lines = [
        *(variant[0] for variant in (*module.ARRIVAL_VAS, *module.RETURN_VAS)),
        module.ARRIVAL_DONE_VAS[0],
        module.RETURN_DONE_VAS[0],
        module.FAREWELL_VAS[0],
        module.HINT_VAS["pierre"],
    ]
    rabbit_lines = [
        *module.FIRST_VISIT_VAS,
        module.WAY_IN_VA,
        *(variant[1] for variant in module.ARRIVAL_VAS),
        module.ARRIVAL_DONE_VAS[1],
        module.RETURN_DONE_VAS[1],
        module.FAREWELL_VAS[1],
        module.RABBIT_IDLE_VA,
        module.HINT_VAS["rabbit"],
    ]
    for speaker, addresses in ((pierre, pierre_lines), (rabbit, rabbit_lines)):
        write_spoken_lines(image, speaker, addresses)
        for address in addresses:
            queue = side_queue if address == module.FIRST_VISIT_VAS[5] else main_queue
            image.write_immediate((address + clip_tables.QUEUE_DISTANCE, *clip_tables.PUSH_GLOBAL), queue)
    write_run_lines(image, pierre, module.PIERRE_IDLE, 3)
    image.write_immediate((module.PIERRE_IDLE_QUEUE_VA, *clip_tables.PUSH_GLOBAL), main_queue)
    first_idle = table_readers.read_code_immediate(image, module.PIERRE_IDLE[0], *table_readers.ADD_EAX)
    image.write_immediate((module.HINT_VAS["pierre"], *table_readers.PUSH_DWORD), first_idle)


def write_feelings(image):
    module = feelings_tables
    pierre, rabbit, singer = module.SPEAKERS
    write_pick_counts(image, module.PICK_COUNTS)
    first_visit = module.FIRST_VISIT_VAS
    write_spoken_lines(image, pierre, [first_visit[0], *first_visit[2:4], module.GREETING_START_VAS[1]])
    write_spoken_lines(
        image, rabbit, [first_visit[1], *first_visit[4:], module.GREETING_START_VAS[0], module.GREETING_END_VA]
    )
    write_spoken(image, singer, module.SINGER_HINT_VA)
    write_run_lines(image, pierre, module.GREETINGS, 2)
    runs = (module.RABBIT_HINTS, module.IDLE, module.QUESTION_OPENINGS, module.QUESTION_REQUESTS, module.MUSIC)
    for count, run in enumerate(runs, start=2):
        image.write_run(run, count)
    image.write_immediate(module.SILENT_OPENING, SILENT_OPENING)
    image.write_run(module.WRONG_OPENINGS, 3, extra=3)
    image.write(*module.WRONG_OPENING_DOUBLED)
    for address in (module.NAMES_VA, *module.DESCRIPTION_VAS):
        image.write_key(address, module.FEELING_COUNT, table_readers.ADD_EAX)
    for address in (
        *module.FAREWELL_VAS,
        module.ASK_AGAIN_VA,
        module.WRONG_DESCRIBES_VA,
        module.WRONG_NAMES_VA,
        *(address for variant in module.RIGHT_VAS for address in variant if address is not None),
        module.PAINTING_SOUND_VA,
        module.VANISH_SOUND_VA,
    ):
        image.write_key(address)
    for index, ((table_row, size_row), feelings) in enumerate(zip(module.CLASS_ROWS, CLASSES, strict=True)):
        write_table(image, table_row, TABLE_START + 0x40 * index, feelings)
        image.write_immediate(size_row, len(feelings))
    image.write_immediate(module.CLASS_TWO_SOLVED, 3)
    write_table(image, module.PAINT_OFFSETS, TABLE_START + 0x100, PAINT_OFFSETS)


def write_missing_notes(image):
    module = missing_notes_tables
    image.write_immediate((module.LAST_TUNE_VA, *table_readers.COMPARE_EAX), module.TUNE_COUNT - 1)
    image.write_immediate(module.TUNE_CASES, CASE_TABLE)
    first_case = CASE_TABLE + 4 * module.TUNE_COUNT
    cases = [first_case + 12 * index for index in reversed(range(module.TUNE_COUNT))]
    image.write(CASE_TABLE, struct.pack(f"<{len(cases)}I", *cases))
    for case in cases:
        image.write_key(case, 1, module.LOAD_TITLE)
        image.write_key(case + module.SONG_DISTANCE, 1, module.LOAD_SONG)
    for count, run in enumerate(module.RUNS.values(), start=2):
        image.write_run(run, count)
    image.write_immediate(module.HELD_BACK_OPENING, 1)
    image.write_immediate(module.ROUND_COUNT, 5)
    for address, *reader in module.ROUND_ROWS.values():
        image.write_key(address, 5, reader)
    address, *reader = module.NOTE_GESTURES
    image.write_key(address, module.NOTE_COUNT, reader)
    for (address, *reader), count in module.NOTE_SOUND_ROWS.values():
        image.write_key(address, module.NOTE_COUNT, reader)
        image.write_immediate(count, module.NOTE_COUNT)
    for address in (
        *module.FIRST_VISIT_VAS,
        *module.HELP_VAS,
        module.CLOSING_GESTURE_VA,
        module.PLAYING_TRACK_VA,
        module.GAP_SOUND_VA,
    ):
        image.write_key(address)


def write_picture_painting(image):
    module = picture_painting_tables
    for address in (
        *module.KEY_VAS.values(),
        *(address for addresses in module.LIST_VAS.values() for address in addresses),
        *module.TOUR_VAS.values(),
        *module.TOUR_STAMP_VAS,
    ):
        image.write_key(address)
    for row, count in module.COUNTS.items():
        image.write_immediate(row, count)
    for count, name in enumerate(("greetings", "remarks", "farewells", "idle"), start=2):
        image.write_run(module.RUNS[name], count)
    idle_end = image.next_key
    address, count = module.RUNS["hand_full"]
    image.write_immediate(count, 2)
    image.write_immediate((address, *table_readers.ADD_EAX), idle_end - 2)
    for address in module.SLOT_RUN_VAS.values():
        image.write_key(address, module.SLOT_COUNT, table_readers.ADD_EAX)
    image.write_immediate(module.PAINTING_GESTURE_COUNT, 2)
    for (address, *reader), count in ((module.PAINTING_GESTURES, 2), (module.COLOR_SOUNDS, module.COLOR_COUNT)):
        image.write_key(address, count, reader)
    first_tool_sound = image.next_key
    image.next_key += 2 * module.TOOL_COUNT
    for index, (row, doubling_code) in enumerate(module.TOOL_SOUND_ROWS.values()):
        image.write(row[0] - len(doubling_code), doubling_code)
        image.write_immediate(row, first_tool_sound + index)


def melody_text(row_count=missing_notes_tables.TUNE_COUNT * missing_notes_tables.PHRASE_COUNT):
    phrases = [PHRASE_TEXTS[index % len(PHRASE_TEXTS)] for index in range(row_count)]
    return joined([f"tune\t{phrase}\tother" for phrase in phrases])


def studio_resources():
    return {entries.TEXT: {str(texts.MELODY_ID): melody_text()}}


def studio_frames():
    return dict.fromkeys(feelings_tables.FIGURE_SHEETS, feelings_tables.FEELING_COUNT)


def write_all(image):
    write_studio(image)
    write_feelings(image)
    write_missing_notes(image)
    write_picture_painting(image)
