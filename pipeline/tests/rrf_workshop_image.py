from pipeline.games.rrf import (
    animal_map_tables,
    animal_riddles_tables,
    board_measure_tables,
    clip_tables,
    entries,
    table_readers,
    texts,
    workshop_tables,
)
from pipeline.tests.rrf_store_image import write_shared_key
from pipeline.tests.rrf_treehouse_image import write_pick_counts, write_spoken, write_spoken_lines, write_table
from pipeline.tests.test_rrf_texts import joined

TABLE_START = 0x0043F000
THROW = [1, -5, 2, -4, 3, 0, 2, 4, 1, 5]
UNITS = [80, 50, 20]
PUSH_STEPS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
DRAWS = [[(3, 1), (3, 1), (4, 2)], [(3, 2), (4, 2), (5, 3)], [(3, 2), (3, 3), (6, 2)]]
RIGHT_NAMES = ["name1", "name2", "", "name3", "name4", "", "", "unknown", "", ""]
WRONG_NAMES = ["name5", "", "name6", "name7", "", ""]
ANIMAL_COUNT = 8
PUSH_VARIABLE = 0x00441100


def write_run_lines(image, variable, run, count):
    image.write_run(run, count)
    image.write_immediate((run[0] - clip_tables.RUN_SPEAKER_DISTANCE, *clip_tables.PUSH_GLOBAL), variable)


def write_workshop(image):
    module = workshop_tables
    babs, rabbit = module.SPEAKERS
    (queue,) = module.QUEUES
    image.write_key(module.MUSIC_VA)
    write_pick_counts(image, module.PICK_COUNTS)
    babs_lines = [
        *(variant[0] for variant in (*module.ARRIVAL_VAS, *module.RETURN_VAS)),
        *module.ENTRY_VAS.values(),
        module.IDLE_VAS[0],
        module.HINT_VAS["babs"],
    ]
    rabbit_lines = [
        *module.FIRST_VISIT_VAS,
        module.WAY_IN_VA,
        *(variant[1] for variant in (*module.ARRIVAL_VAS, *module.RETURN_VAS)),
        *module.ARRIVAL_DONE_VAS,
        *module.RETURN_DONE_VAS,
        *module.FAREWELL_VAS,
        module.IDLE_VAS[1],
        module.HINT_VAS["rabbit"],
    ]
    for speaker, addresses in ((babs, babs_lines), (rabbit, rabbit_lines)):
        write_spoken_lines(image, speaker, addresses)
        for address in addresses:
            image.write_immediate((address + clip_tables.QUEUE_DISTANCE, *clip_tables.PUSH_GLOBAL), queue)


def write_animal_map(image):
    module = animal_map_tables
    babs, rabbit, singer = module.SPEAKERS
    write_pick_counts(image, {**module.PICK_COUNTS, module.USUAL_MUSIC_ODDS_VA: module.USUAL_MUSIC_ODDS})
    for name, value in (("habitat_count", module.HABITAT_COUNT), ("single_set_habitat", 1), ("solved_for_class_two", 4)):
        image.write_immediate(module.NUMBERS[name], value)
    write_spoken_lines(image, babs, [*module.FIRST_VISIT_VAS, module.HINT_VAS["babs"], module.IDLE_VAS[0]])
    write_spoken_lines(image, rabbit, [module.WAY_IN_VA, module.HINT_VAS["rabbit"], module.IDLE_VAS[1], module.WAY_OUT_VA])
    write_spoken(image, singer, module.HINT_VAS["singer"])
    write_run_lines(image, babs, module.GREETINGS, 2)
    write_run_lines(image, babs, module.FAREWELLS, 3)
    for run, count in ((module.WRONG, 4), (module.RIGHT, 3), (module.SOLVED, 2)):
        image.write_run(run, count)
    image.write_key(module.HABITAT_CLIPS[0], module.HABITAT_COUNT, module.HABITAT_CLIPS[1:])
    image.write_key(module.SET_CLIPS_VA, module.SET_COUNT, table_readers.ADD_EAX)
    first_music = image.write_run(module.MUSIC_CHOICES, 3)
    image.write_immediate((module.USUAL_MUSIC_VA, *table_readers.PUSH_DWORD), first_music)
    for address in (module.WRONG_SOUND_VA, module.RIGHT_SOUND_VA, *module.CROOK_SOUND_VAS):
        image.write_key(address)


def write_animal_riddles(image):
    module = animal_riddles_tables
    write_table(image, module.LINE_THROW, TABLE_START, THROW)
    write_table(image, module.LOG_THROW, TABLE_START + 0x100, THROW[::-1])
    for run, count in ((module.RIDDLE_OPENERS, 4), (module.PRAISE, 3), (module.SUMMARY_OPENERS, 2)):
        image.write_run(run, count)
    address, *reader = module.REWARD_END_BASE
    image.write_key(address, 3, reader)
    image.write_immediate(module.REWARD_END_COUNT, 3)
    write_shared_key(image, module.CLUE_ROWS, 3)
    for addresses in (*module.BUTTON_HELP_ROWS, module.CLUE_JOINT_VAS, *module.GESTURE_VAS.values()):
        write_shared_key(image, [(address, *table_readers.PUSH_DWORD) for address in addresses])
    address, *reader = module.ANIMAL_BASE
    image.write_key(address, ANIMAL_COUNT, reader)
    for address in (*module.FIRST_VISIT_VAS, module.GREETING_VA, module.FOUND_VA, *module.IDLE_VAS):
        image.write_key(address)


def write_draw(image, addresses, number_range, lowest):
    for address, (distance, add_code, increment_code) in zip(addresses, board_measure_tables.LOWEST_CODES, strict=True):
        image.write_immediate((address, *table_readers.PUSH_BYTE), number_range)
        if lowest == 1:
            image.write(address + distance, increment_code)
        else:
            image.write_immediate((address + distance, add_code, 1), lowest)


def write_board_measure(image):
    module = board_measure_tables
    babs, rabbit = module.SPEAKERS
    write_table(image, module.UNITS, TABLE_START + 0x200, UNITS)
    write_table(image, module.PUSH_STEPS, TABLE_START + 0x300, PUSH_STEPS)
    image.write_immediate(module.PUSH_STEP_COUNT_ROW, module.PUSH_STEP_COUNT)
    for level_vas, draws in zip(module.DRAW_VAS, DRAWS, strict=True):
        for addresses, draw in zip(level_vas, draws, strict=True):
            write_draw(image, addresses, *draw)
    write_spoken_lines(image, babs, [module.FIRST_VISIT_VAS[0], *module.FIRST_VISIT_VAS[2:]])
    write_spoken(image, rabbit, module.FIRST_VISIT_VAS[1])
    image.write_immediate(module.COMMON_OPENER_COUNT, 3)
    image.write_immediate(module.LEVEL_THREE_FIRST_OPENER, 3)
    image.write_immediate(module.LEVEL_THREE_OPENER_COUNT, 2)
    first_opener = image.next_key
    image.next_key += 10
    image.write_immediate(module.OPENER_BASE, first_opener)
    image.write_immediate(module.CLOSER_BASE, first_opener + 1)
    image.write_key(module.AMOUNT_VA, module.AMOUNT_COUNT + 1, table_readers.ADD_EAX)
    for address, *reader in module.UNIT_NAME_ROWS:
        image.write_key(address, module.UNIT_NAME_FORMS, reader)
    for address, *reader in (module.FINISHED, module.RABBIT_FINISHED):
        image.write_key(address, module.PROJECT_COUNT, reader)
    runs = (module.GREETINGS, module.NOT_MEASURED, module.PRAISE, *module.WRONG_RUNS.values(), module.IDLE, module.FINISH_ENDS)
    for count, run in enumerate(runs, start=2):
        image.write_run(run, count)
    for address in (
        module.HALF_VA,
        *(address for addresses in (*module.TIP_VAS, *module.HELP_VAS.values()) for address in addresses),
        *module.HELP_LEVEL_VAS.values(),
        module.RABBIT_LINE_VA,
    ):
        image.write_key(address)
    for addresses in module.GESTURE_VAS.values():
        write_shared_key(image, [(address, *table_readers.PUSH_DWORD) for address in addresses])
    image.write(*module.OTHER_BEHIND_CODE)
    image.write_immediate(module.LAST_BEHIND, image.next_key + 1)
    image.next_key += 2
    image.write_immediate(module.LAST_PUSH_PROJECT, module.LAST_PROJECT)
    for index, (load, play) in enumerate((module.PUSH_TRACK_VAS, module.LAST_PUSH_TRACK_VAS)):
        image.write_key(load)
        variable = PUSH_VARIABLE + 4 * index
        image.write_immediate((load + clip_tables.STORE_DISTANCE, *clip_tables.STORE_EAX), variable)
        image.write_immediate((play, *module.LOAD_ESI), variable)


def riddle_text(levels=animal_riddles_tables.LEVELS):
    lines = []
    for level in levels:
        lines.append(f"Level {level} - 1")
        lines.append(",".join(["1", "3" if level == 3 else "", f"text {level}", *RIGHT_NAMES, *WRONG_NAMES]))
    return joined(lines)


def workshop_resources():
    riddle_id, name_id = texts.RIDDLE_IDS
    names = joined([f"name{index}" for index in range(texts.RIDDLE_NAME_LIMIT)])
    return {entries.TEXT: {str(riddle_id): riddle_text(), str(name_id): names}}


def workshop_frames():
    return {animal_riddles_tables.ANIMAL_SHEET: ANIMAL_COUNT}


def write_all(image):
    write_workshop(image)
    write_animal_map(image)
    write_animal_riddles(image)
    write_board_measure(image)
