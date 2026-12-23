import struct

from pipeline.games.rrf import (
    clip_tables,
    entries,
    missing_words_tables,
    picture_spelling_tables,
    table_readers,
    texts,
    treehouse_tables,
    word_blends_tables,
)
from pipeline.tests.test_rrf_texts import joined, passage_table

TABLE_START = 0x0043D000
SPELLING_CLASSES = [1, 2, 2]
SPELLING_ROWS = ["zaz z o i", "zaz a o i", "pup p k t", "pup u k t", "mim m w v", "mim i w v"]
NEVER_DEALT = 2
BLENDS = ["qa", "qb", "qc", "qd", "qe", "qf"]
PASSAGE_TEXT = b"Aa\x03b \x01 c\x03d \x02."
PASSAGE_CHOICES = [(0, b"up", b"XS"), (1, b"in", b"XC"), (2, b"on", b"CX"), (7, b"at", b"SC")]
SPOKEN_WORDS = ["UP", "ON", "IN"]
PHRASES_PER_PAGE = 3
RECT = [1, 2, 3, 4]
RECT_COUNTS = [4, 1, 1, 1, 1, 2]
WORD = missing_words_tables.WORD


def write_spoken(image, variable, address, count=1, reader=table_readers.PUSH_DWORD, distance=8):
    image.write_immediate((address - distance, *clip_tables.PUSH_GLOBAL), variable)
    return image.write_key(address, count, reader)


def write_spoken_lines(image, variable, addresses):
    for address in addresses:
        write_spoken(image, variable, address)


def write_pick_counts(image, counts):
    for address, count in counts.items():
        image.write_immediate((address, *table_readers.PUSH_BYTE), count)


def write_table(image, row, address, values):
    image.write_immediate(row, address)
    image.write(address, struct.pack(f"<{len(values)}i", *values))


def write_treehouse(image):
    module = treehouse_tables
    owl, rabbit = module.SPEAKERS
    main_queue, side_queue = module.QUEUES
    image.write_key(module.MUSIC_VA)
    write_pick_counts(image, module.PICK_COUNTS)
    owl_lines = [address for variant in module.RETURN_VAS for address in variant] + list(module.HINT_VAS["owl"][0])
    rabbit_lines = [
        *module.FIRST_VISIT_VAS,
        module.WAY_IN_VA,
        *(address for variant in module.ARRIVAL_VAS for address in variant),
        *module.ARRIVAL_DONE_VAS,
        *module.RETURN_DONE_VAS,
        *module.FAREWELL_VAS,
        *(address for choice in module.IDLE_VAS for variant in choice for address in variant),
        *(address for variant in module.HINT_VAS["rabbit"] for address in variant),
    ]
    write_spoken_lines(image, owl, owl_lines)
    write_spoken_lines(image, rabbit, rabbit_lines)
    for address in owl_lines + rabbit_lines:
        queue = side_queue if address == module.FIRST_VISIT_VAS[4] else main_queue
        image.write_immediate((address + clip_tables.QUEUE_DISTANCE, *clip_tables.PUSH_GLOBAL), queue)


def write_picture_spelling(image):
    module = picture_spelling_tables
    talker, rabbit, singer = module.SPEAKERS
    word_count = len(SPELLING_CLASSES)
    write_pick_counts(image, module.PICK_COUNTS)
    image.write_immediate(module.WORD_COUNT, word_count)
    image.write_immediate(module.CLASS_TWO_SOLVED, 5)
    image.write_immediate(module.NEVER_DEALT, NEVER_DEALT)
    write_table(image, module.WORD_CLASS_TABLE, TABLE_START, SPELLING_CLASSES)
    write_table(image, module.PRAISE_TABLE, TABLE_START + 0x100, [20001 + ii for ii in range(word_count)])
    write_table(image, module.WORD_CLIP_TABLE, TABLE_START + 0x200, [20101 + ii for ii in range(word_count)])
    write_table(image, module.WRONG_CLIP_TABLE, TABLE_START + 0x300, [20201 + ii for ii in range(4 * word_count)])
    write_spoken_lines(image, talker, [*module.FIRST_QUESTION_VAS, *module.GREETING_VAS[0], *module.GREETING_VAS[1]])
    write_spoken_lines(image, rabbit, [module.FIRST_RABBIT_VA, *(address for (address,) in module.HINT_VAS["rabbit"])])
    write_spoken_lines(image, singer, module.HINT_VAS["singer"][0])
    for address in (
        module.WRONG_OPENING_VA,
        *module.WRONG_FIRST_LETTER_VAS,
        *module.WRONG_LATER_LETTER_VAS,
        *module.RIGHT_VAS,
        module.SOLVED_CLIP_VA,
        module.LETTER_SOUND_VA,
        module.USED_LETTER_SOUND_VA,
    ):
        image.write_key(address)


def write_missing_words(image):
    module = missing_words_tables
    write_pick_counts(image, module.PICK_COUNTS)
    for addresses in (module.TURN_TO_PLAYER_VAS, module.TURN_BACK_VAS):
        key = image.write_key(addresses[0])
        for address in addresses[1:]:
            image.write_immediate((address, *table_readers.PUSH_DWORD), key)
    for run, count in ((module.GREETINGS, 3), (module.GREETING_SOUNDS, 2), (module.IDLE, 3), (module.PRAISE, 6)):
        image.write_run(run, count)
    variants = [part for variant in module.WRONG_GRAMMAR + module.WRONG_SENSE for part in variant if part != WORD]
    for address in (
        *module.FIRST_VISIT_VAS,
        *module.EXPLANATION_VAS,
        module.WRONG_OPENING_VA,
        *variants,
        *module.SOUND_VAS.values(),
    ):
        image.write_key(address)
    image.write_key(module.STORY_FINISHED_VA, 8, clip_tables.ADD_ESI)
    row_size = module.RECTS_PER_ROW * module.RECT_FIELDS
    rows = [RECT * count + [0] * (row_size - 4 * count) for count in RECT_COUNTS]
    write_table(image, module.TURN_TABLE, TABLE_START + 0x400, [0] * row_size + [value for row in rows for value in row])


def write_word_blends(image):
    module = word_blends_tables
    owl, helper = module.SPEAKERS
    write_pick_counts(image, module.PICK_COUNTS)
    image.write(*module.EXPLANATION_STEP)
    for row, value in (
        (module.FIGURE_COUNT, len(BLENDS)),
        (module.PLACE_COUNT, 3),
        (module.QUESTION_COUNT, 4),
        (module.EXPLANATION_COUNT, 2),
        (module.IDLE_COUNT, 3),
        (module.REWARD_COUNT, 4),
        (module.REWARD_EXTRA, 1),
        (module.REWARD_ENDING_LIMIT, 2),
    ):
        image.write_immediate(row, value)
    for (address, *reader), count in (
        (module.FIGURE_BASE, len(BLENDS)),
        (module.QUESTION_BASE, 4),
        (module.TURN_BASE, 3),
        (module.CARRY_HELPER, 3),
        (module.CARRY_FIGURE, 3),
        (module.REWARD_SHEET_BASE, 4),
    ):
        image.write_key(address, count, reader)
    image.write_run(module.PRAISE_CLIPS, 8)
    image.write_run(module.PRAISE_SECOND, 2)
    for address in (
        module.PRAISE_TURN_VA,
        module.PRAISE_TURN_BACK_VA,
        *module.SOUND_VAS.values(),
        *(address for parts in module.ACTION_VAS.values() for address in parts.values()),
    ):
        image.write_key(address)
    image.write_immediate((module.WORD_SPEAKER_VA, *clip_tables.PUSH_GLOBAL), owl)
    begin, explanation, end = module.EXPLANATION_VAS
    write_spoken(image, helper, explanation, 6, clip_tables.ADD_EBX)
    hint_begin, hint, hint_end = module.HINT_VAS
    write_spoken(image, owl, hint, 3, clip_tables.ADD_EBX)
    idle_owl, idle_begin, idle_helper, idle_end = module.IDLE_VAS
    write_spoken(image, owl, idle_owl, 3, table_readers.ADD_EAX, module.IDLE_SPEAKER_DISTANCE)
    write_spoken(image, helper, idle_helper, 3, clip_tables.ADD_EBX)
    wrong_opening, wrong_by_level = module.WRONG_SECOND_VAS
    write_spoken(image, owl, wrong_by_level, 3, table_readers.ADD_EAX)
    write_spoken(image, owl, module.REWARD_OWL_VA, 4, table_readers.ADD_EAX, module.REWARD_OWL_DISTANCE)
    write_spoken(image, helper, module.REWARD_HELPER_VA, 4, clip_tables.ADD_EDX, module.REWARD_HELPER_DISTANCE)
    write_spoken(image, owl, module.REWARD_ENDING_VA, 3, table_readers.ADD_EAX)
    write_spoken_lines(image, owl, [address for variant in module.GREETING_VAS for address in variant])
    write_spoken_lines(image, owl, [hint_begin, hint_end, *module.WRONG_FIRST_VAS, wrong_opening])
    write_spoken_lines(image, owl, [module.REWARD_TURN_VA, module.REWARD_TURN_BACK_VA])
    write_spoken_lines(image, helper, [begin, end, idle_begin, idle_end, module.REWARD_EXTRA_VA])
    write_spoken_lines(image, helper, module.FIRST_VISIT_VAS)
    write_spoken_lines(image, helper, [*module.FIRST_VISIT_LEVEL_VAS, module.FIRST_VISIT_END_VA])


def phrase_keys():
    keys = []
    for story_letter in missing_words_tables.STORY_LETTERS:
        for index in range(4 * PHRASES_PER_PAGE):
            key = f"{story_letter}{index + 1:02d}"
            keys.append(key)
            endings = ([], ["", "XA", "XB"], ["XA"])[index % PHRASES_PER_PAGE]
            keys += [f"{key}{level}{ending}" for level in missing_words_tables.LEVEL_LETTERS for ending in endings]
    return keys


def blend_texts():
    words, word_sounds, choice_sounds = [], [], []
    for index, name in enumerate(BLENDS):
        choices = " ".join(BLENDS[(index + offset) % len(BLENDS)] for offset in range(3))
        columns = (f"{name}z", f"z{name}z", f"z{name}")
        header = f"{name} - 1 1 1"
        words += [header, "  " + "  ".join(f"{word} {choices}" for word in columns)]
        word_sounds += [header, "  " + "  ".join(f"{100 + 3 * index + column} - - -" for column in range(3))]
        numbers = [200 + 9 * index + offset for offset in range(9)]
        choice_sounds += [header, "  " + "  ".join(f"- {numbers[ii]} {numbers[ii + 1]} {numbers[ii + 2]}" for ii in (0, 3, 6))]
    return [joined(words), joined(word_sounds), joined(choice_sounds)]


def treehouse_texts():
    return {
        str(texts.LETTER_ID): joined(SPELLING_ROWS),
        str(texts.PHRASE_KEY_ID): joined(phrase_keys()),
        str(texts.SPOKEN_WORD_ID): joined(SPOKEN_WORDS),
        **{str(text_id): payload for text_id, payload in zip(texts.BLEND_IDS, blend_texts())},
    }


def treehouse_resources():
    table = passage_table(PASSAGE_TEXT, PASSAGE_CHOICES)
    return {
        entries.TEXT: treehouse_texts(),
        entries.PASSAGE_TABLE: {str(resource_id): table for resource_id in missing_words_tables.PASSAGE_IDS},
    }


def treehouse_frames():
    return {picture_spelling_tables.WORD_SHEET: len(SPELLING_CLASSES)}


def write_all(image):
    write_treehouse(image)
    write_picture_spelling(image)
    write_missing_words(image)
    write_word_blends(image)
