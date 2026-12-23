from pipeline.games.rrf import animations, clip_tables, entries, table_readers, texts
from pipeline.games.rrf.table_readers import DataTableError

TALKER = "talker"
RABBIT = "rabbit"
SINGER = "singer"
SPEAKERS = {0x00442CD8: TALKER, 0x00442CF4: RABBIT, 0x00442CF0: SINGER}
WORD_SHEET = "1004"
ROWS_PER_WORD = 2
WRONG_LETTERS = 2
WORD_COUNT = (0x00419490, *table_readers.PUSH_BYTE)
PICK_COUNTS = {0x004194BC: ROWS_PER_WORD, 0x004199C1: 2, 0x00419F79: 2}
CLASS_TWO_SOLVED = (0x00419470, bytes.fromhex("803d81ce4300"), 1)
NEVER_DEALT = (0x004194AE, bytes.fromhex("833d5c2d4400"), 1)
WORD_CLASS_TABLE = (0x004194A5, bytes.fromhex("3b1c95"), 4)
PRAISE_TABLE = (0x00419B5B, *clip_tables.PUSH_INDEXED_EAX)
WORD_CLIP_TABLE = (0x00419B91, *clip_tables.PUSH_INDEXED_EDX)
WRONG_CLIP_TABLE = (0x00419BF9, bytes.fromhex("8d0cd5"), 4)
FIRST_QUESTION_VAS = (0x004197E2, 0x00419801, 0x00419820, 0x0041983F)
FIRST_RABBIT_VA = 0x004199A7
GREETING_VAS = (
    (0x00419860, 0x0041987F, 0x0041989E, 0x004198BD),
    (0x004198DE, 0x004198FD, 0x0041991C, 0x0041993B),
)
HINT_VAS = {RABBIT: ((0x00419F93,), (0x00419FB4,)), SINGER: ((0x0041A00C,),)}
WRONG_OPENING_VA = 0x00419BC6
WRONG_FIRST_LETTER_VAS = (0x00419C1E, 0x00419C53)
WRONG_LATER_LETTER_VAS = (0x00419C6C, 0x00419CA2)
RIGHT_VAS = (0x00419B74, 0x00419BAA)
SOLVED_CLIP_VA = 0x00419E00
LETTER_SOUND_VA = 0x00418EC8
USED_LETTER_SOUND_VA = 0x00418ED8


def read_table(image, resource_index):
    def lines(addresses):
        return clip_tables.read_lines(image, SPEAKERS, addresses)

    def keys(addresses):
        return [table_readers.read_key(image, address) for address in addresses]

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    return {
        "first_visit": lines((*FIRST_QUESTION_VAS, FIRST_RABBIT_VA)),
        "greetings": [lines(variant) for variant in GREETING_VAS],
        "first_visit_question": lines(FIRST_QUESTION_VAS),
        "hints": {speaker: [lines(variant) for variant in variants] for speaker, variants in HINT_VAS.items()},
        "answer_wrong": {
            "opening": table_readers.read_key(image, WRONG_OPENING_VA),
            "first_letter": keys(WRONG_FIRST_LETTER_VAS),
            "later_letter": keys(WRONG_LATER_LETTER_VAS),
        },
        "answer_right": keys(RIGHT_VAS),
        "solved_clip": table_readers.read_key(image, SOLVED_CLIP_VA),
        "letter_sound": table_readers.read_key(image, LETTER_SOUND_VA),
        "used_letter_sound": table_readers.read_key(image, USED_LETTER_SOUND_VA),
        "solved_for_class_two": table_readers.read_code_immediate(image, *CLASS_TWO_SOLVED),
        "never_dealt": table_readers.read_code_immediate(image, *NEVER_DEALT),
        "words": read_words(image, resource_index),
    }


def read_words(image, resource_index):
    word_count = table_readers.read_code_immediate(image, *WORD_COUNT)
    rows = texts.read_letter_rows(resource_index[entries.TEXT][str(texts.LETTER_ID)])
    if len(rows) != word_count * ROWS_PER_WORD:
        raise DataTableError(f"{len(rows)} letter rows for {word_count} words")

    def numbers(row, count):
        return table_readers.read_int_table(image, table_readers.read_code_immediate(image, *row), count)

    word_classes = numbers(WORD_CLASS_TABLE, word_count)
    word_clips = numbers(WORD_CLIP_TABLE, word_count)
    praise_clips = numbers(PRAISE_TABLE, word_count)
    wrong_clips = [str(clip) for clip in numbers(WRONG_CLIP_TABLE, len(rows) * WRONG_LETTERS)]
    words = []
    for word_index in range(word_count):
        questions = []
        for row_index in range(word_index * ROWS_PER_WORD, (word_index + 1) * ROWS_PER_WORD):
            row = rows[row_index]
            questions.append(
                {
                    "word": row.word,
                    "right": row.right,
                    "wrong": list(row.wrong),
                    "wrong_clips": wrong_clips[row_index * WRONG_LETTERS : (row_index + 1) * WRONG_LETTERS],
                }
            )
        words.append(
            {
                "class": word_classes[word_index],
                "word_clip": str(word_clips[word_index]),
                "praise_clip": str(praise_clips[word_index]),
                "questions": questions,
            }
        )
    return words


def clips_of(table):
    speeches = [
        table["first_visit"],
        table["first_visit_question"],
        *table["greetings"],
        *(variant for variants in table["hints"].values() for variant in variants),
    ]
    clips = {line["clip"] for speech in speeches for line in speech}
    wrong = table["answer_wrong"]
    clips |= {wrong["opening"], *wrong["first_letter"], *wrong["later_letter"]}
    clips |= {*table["answer_right"], table["solved_clip"]}
    for word in table["words"]:
        clips |= {word["word_clip"], word["praise_clip"]}
        clips.update(clip for question in word["questions"] for clip in question["wrong_clips"])
    return clips


def resource_keys_of(table):
    return clip_tables.merge_kinds(
        {entries.SOUND: {table["letter_sound"], table["used_letter_sound"]}, entries.ANIMATION: {WORD_SHEET}},
        clip_tables.clip_kinds(clips_of(table)),
    )


def validate(table, resource_index):
    words = table["words"]
    if not 0 <= table["never_dealt"] < len(words):
        raise DataTableError(f"word {table['never_dealt']} does not exist")
    dealt = {word["class"] for index, word in enumerate(words) if index != table["never_dealt"]}
    if dealt != {1, 2} or {word["class"] for word in words} != {1, 2}:
        raise DataTableError(f"the spelling words have classes {sorted(dealt)}")
    for word_index, word in enumerate(words):
        if len({question["word"] for question in word["questions"]}) != 1:
            raise DataTableError(f"the rows of spelling word {word_index} differ")
        for question in word["questions"]:
            if len({question["right"], *question["wrong"]}) != 1 + WRONG_LETTERS:
                raise DataTableError(f"spelling word {word_index} offers a letter twice")
    frames = animations.frame_count(resource_index[entries.ANIMATION][WORD_SHEET])
    if frames != len(words):
        raise DataTableError(f"{len(words)} spelling words have {frames} pictures")
