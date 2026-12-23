from pipeline.games.rrf import (
    clip_tables,
    coin_counter_tables,
    entries,
    store_tables,
    table_readers,
    texts,
    week_days_tables,
    word_problems_tables,
)
from pipeline.tests.rrf_treehouse_image import write_pick_counts, write_spoken, write_spoken_lines, write_table
from pipeline.tests.test_rrf_sounds import animation_track
from pipeline.tests.test_rrf_texts import joined

TABLE_START = 0x0043E000
NO_DAY = week_days_tables.NO_DAY
WEEK_ROWS = ([0, 1, NO_DAY] * 4, [2, 3, 4] * 4)
HOP_EARLY_STEPS = (2, 3, 3)
HOP_MIDDLE_FRAME = 10
HOP_LATE_STEPS = (12, 2, 2)
HOP_FRAMES = [2, 5, 8, 10, 12, 14, 16]
ROLL_IN_EDGES = [0, 200, 300, -1]
ROLL_OUT_EDGES = [300, 200]
COIN_VARIABLE = 0x00441000


def write_store(image):
    module = store_tables
    cub, papa_bear, rabbit = module.SPEAKERS
    main_queue, side_queue = module.QUEUES
    image.write_key(module.MUSIC_VA)
    write_pick_counts(image, module.PICK_COUNTS)
    beside = (module.FIRST_VISIT_VAS[1], module.FIRST_VISIT_VAS[12], module.PAPA_BEAR_HINT_VAS[0])
    papa_bear_lines = [
        module.PAPA_BEAR_HINT_VAS[1],
        *(address for variant in module.RETURN_VAS for address in variant),
        *module.ENTRY_VAS.values(),
    ]
    rabbit_lines = [
        *module.FIRST_VISIT_VAS,
        module.WAY_IN_VA,
        *(address for variant in module.ARRIVAL_VAS for address in variant),
        *module.ARRIVAL_DONE_VAS,
        *module.RETURN_DONE_VAS,
        *module.FAREWELL_VAS,
        *module.RABBIT_HINT_VAS,
        module.IDLE_VAS[-1],
    ]
    rabbit_lines = [address for address in rabbit_lines if address not in beside]
    for speaker, addresses in ((cub, beside), (papa_bear, papa_bear_lines), (rabbit, rabbit_lines)):
        write_spoken_lines(image, speaker, addresses)
        for address in addresses:
            queue = side_queue if address in beside else main_queue
            image.write_immediate((address + clip_tables.QUEUE_DISTANCE, *clip_tables.PUSH_GLOBAL), queue)
    image.write_run(module.CUB_HINTS, module.CUB_HINT_COUNT)
    image.write_immediate((module.CUB_HINT_SPEAKER_VA, *clip_tables.PUSH_GLOBAL), cub)


def write_week_days(image):
    module = week_days_tables
    turtle, rabbit, singer = module.SPEAKERS
    write_pick_counts(image, module.PICK_COUNTS)
    image.write_immediate((module.ROW_LENGTH_VA, *table_readers.COMPARE_EBX), module.SPOT_COUNT)
    write_table(image, module.PLACES, TABLE_START, list(range(2 * module.DAY_COUNT)))
    write_table(image, module.WAITING_SPOTS, TABLE_START + 0x100, list(range(2 * module.SPOT_COUNT)))
    for index, (row, days) in enumerate(zip(module.ROW_TABLES, WEEK_ROWS, strict=True)):
        write_table(image, row, TABLE_START + 0x200 + 0x100 * index, days)
    image.write_immediate(module.CLASS_TWO_SOLVED, 5)
    write_spoken_lines(image, turtle, [*module.FIRST_VISIT_VAS, *module.GREETING_VAS[0], *module.GREETING_VAS[1]])
    question = write_spoken(image, turtle, module.TURTLE_HINT_VA)
    write_spoken(image, turtle, module.IDLE_VA)
    image.write_immediate((module.IDLE_VA, *table_readers.PUSH_DWORD), question)
    write_spoken_lines(image, turtle, [module.WRONG_DAY_FIRST_VAS[1], module.WRONG_DAY_LAST_VAS[0], *module.SOLVED_VAS])
    for address in (module.WRONG_DAY_FIRST_VAS[0], module.WRONG_DAY_LAST_VAS[1]):
        write_spoken(image, turtle, address, module.DAY_COUNT, clip_tables.ADD_EBX)
    write_spoken(image, turtle, module.HOP_CLIP_VA, module.DAY_COUNT, table_readers.ADD_EAX)
    write_spoken_lines(image, rabbit, [module.WAY_IN_VA, module.RABBIT_HINT_VA, module.FAREWELL_VA])
    write_spoken_lines(image, singer, [module.SINGER_HINT_VA])
    image.write_immediate((module.HOP_MIDDLE_FRAME_VA, *module.COMPARE_EDX), HOP_MIDDLE_FRAME)
    steps = zip(module.HOP_EARLY_STEP_VAS + module.HOP_LATE_STEP_VAS, HOP_EARLY_STEPS + HOP_LATE_STEPS, strict=True)
    for address, step in steps:
        image.write_immediate((address, *module.SUBTRACT_EDX), step)
    for address in (module.HOP_TRACK_VA, module.TURTLE_SOUND_VA, module.SPLASH_SOUND_VA, *module.WILDLIFE_SOUND_VAS):
        image.write_key(address)


def write_shared_key(image, rows, count=1):
    (address, *reader), *others = rows
    key = image.write_key(address, count, reader)
    for row in others:
        image.write_immediate(row, key)


def write_word_problems(image):
    module = word_problems_tables
    write_pick_counts(image, module.PICK_COUNTS)
    names = [image.next_key + index for index in range(2 * module.KIND_COUNT)]
    image.next_key += len(names)
    write_table(image, module.KIND_NAMES, TABLE_START + 0x400, names)
    write_table(image, module.KIND_RINGS, TABLE_START + 0x500, list(reversed(range(module.KIND_COUNT))))
    for index, (offsets, (address, *reader)) in enumerate(module.REWARD_ROWS.values()):
        write_table(image, offsets, TABLE_START + 0x600 + 0x100 * index, list(range(module.REWARD_COUNT)))
        image.write_key(address, module.REWARD_COUNT, reader)
    for index, ((table, count), edges) in enumerate(
        ((module.ROLL_IN, ROLL_IN_EDGES), (module.ROLL_OUT, ROLL_OUT_EDGES))
    ):
        write_table(image, table, TABLE_START + 0x800 + 0x100 * index, edges)
        image.write_immediate(count, len(edges))
    write_table(image, module.PLACE_ROWS[2], TABLE_START + 0xA00, [10, 20, 0, 40])
    write_table(image, module.PLACE_ROWS[3], TABLE_START + 0xB00, [11, 21, 31, 40])
    runs = ((module.GREETINGS, 5), (module.NEW_STORY, 3), (module.PRAISE, 2), (module.BETWEEN, 2), (module.ADD_QUESTIONS, 3))
    for run, count in runs:
        image.write_run(run, count)
    image.write_key(module.ADD_OPENERS_VA, module.OPENER_COUNT, table_readers.ADD_EAX)
    for rows in (module.CUB_NUMBER_ROWS, module.PAPA_NUMBER_ROWS):
        write_shared_key(image, rows, module.LARGEST_NUMBER + 1)
    write_shared_key(image, module.COLOR_ROWS, module.COLOR_COUNT)
    for addresses in module.GESTURE_VAS.values():
        write_shared_key(image, [(address, *table_readers.PUSH_DWORD) for address in addresses])
    first_question = image.next_key
    image.next_key += 2 * module.QUESTION_PAIR_COUNT
    for index, row in enumerate(module.TAKE_QUESTION_ROWS):
        image.write_immediate(row, first_question + index)
    for address in (
        *module.FIRST_VISIT_VAS,
        module.GREETING_END_VA,
        module.HELP_VA,
        module.ADD_CLOSE_VA,
        module.TAKE_OPENER_VA,
        *module.AFTER_START_VAS,
        module.AFTER_TAKEN_VA,
        module.BEFORE_COLOR_VA,
        module.TAKE_CLOSE_VA,
        *module.WRONG_VAS.values(),
    ):
        image.write_key(address)


def write_coin_counter(image):
    module = coin_counter_tables
    write_pick_counts(image, module.PICK_COUNTS)
    write_table(image, module.COIN_PLACES, TABLE_START + 0xC00, list(range(2 * module.COIN_COUNT)))
    for index, (load, play) in enumerate(module.COIN_SOUND_VAS):
        image.write_key(load)
        image.write_immediate((load + clip_tables.STORE_DISTANCE, *clip_tables.STORE_EAX), COIN_VARIABLE + 4 * index)
        image.write_immediate((play, *clip_tables.PUSH_GLOBAL), COIN_VARIABLE + 4 * index)
    write_shared_key(image, [(address, *table_readers.PUSH_DWORD) for address in module.REFUSED_VAS])
    write_shared_key(image, module.ONES_ROWS, module.FIRST_TENS_AMOUNT)
    tens, tens_step = module.TENS_ROWS
    image.write_key(tens[0], 10, tens[1:])
    image.write_immediate(tens_step, -2)
    image.write_run(module.SHOW, 4)
    for address in module.PRESENT_COUNT_VAS:
        image.write_immediate((address, *table_readers.COMPARE_EBX), module.PRESENT_COUNT)
    for (compare_address, move_address), (round_index, sheet) in zip(
        module.PRESENT_SHEET_SWAPS, ((1, 2), (2, 1)), strict=True
    ):
        image.write_immediate((compare_address, *table_readers.COMPARE_EBX), round_index)
        image.write_immediate((move_address, *module.MOVE_EBX), sheet)
    for address, *reader in (module.PRESENT_SHEETS, module.PRESENT_RABBITS):
        image.write_key(address, module.PRESENT_COUNT, reader)
    for address in (
        *(address for speech in module.FIRST_VISIT_VAS for address in speech),
        module.GREETING_VA,
        *module.GREETING_END_VAS,
        *module.EXPLAIN_CHOOSING_VAS,
        *module.EXPLAIN_PAYING_VAS,
        *module.IDLE_CHOOSING_VAS,
        module.IDLE_NOTHING_PAID_VA,
        module.IDLE_PAID_VA,
        *module.CHOSEN_VAS,
        *module.CHOSEN_NEXT_VAS,
        module.FIRST_CHOICE_VA,
        module.PRAISE_VA,
        module.TOO_MUCH_PLAIN_VA,
        *module.TOO_MUCH_BEFORE_VAS,
        module.TOO_MUCH_AFTER_VA,
        module.HUNDRED_VA,
        module.ONE_CENT_VA,
        module.CENTS_VA,
        module.PRESENT_VA,
    ):
        image.write_key(address)


def price_of(level, row, column):
    return 10 * level + 2 * row + column


def coins_of(level, row, column):
    return level + row + column


def price_text(levels=coin_counter_tables.LEVELS):
    columns = range(texts.PRICE_SET_COUNT)
    lines = ["Coin Values - 1, 2, 3, 4"]
    for level in levels:
        lines.append(f"Level {level} - Prices 8 x 12")
        lines += [" ".join(str(price_of(level, row, column)) for column in columns) for row in range(12)]
        for stand in range(texts.ITEM_COUNT):
            lines.append("Item")
            rows = range(stand * texts.COIN_COUNT, (stand + 1) * texts.COIN_COUNT)
            lines += [f"coin {' '.join(str(coins_of(level, row, column)) for column in columns)}" for row in rows]
    return joined(lines)


def store_resources(image):
    hop_track = table_readers.read_key(image, week_days_tables.HOP_TRACK_VA)
    return {
        entries.TEXT: {str(texts.PRICE_ID): price_text()},
        entries.TRACK: {hop_track: animation_track([0] * (HOP_FRAMES[-1] + 1))},
    }


def write_all(image):
    write_store(image)
    write_week_days(image)
    write_word_problems(image)
    write_coin_counter(image)
