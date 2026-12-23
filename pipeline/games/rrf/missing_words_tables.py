import re

from pipeline.games.rrf import clip_tables, entries, passages, progress_tables, table_readers, texts
from pipeline.games.rrf.table_readers import PUSH_BYTE, DataTableError

WORD = "word"
PASSAGE_IDS = range(1521, 1529)
STORY_LETTERS = "ABCDEFGH"
LEVEL_LETTERS = "ABC"
PHRASE_SOUND_BASE = 8000
WORD_SOUND_BASE = 9000
OWL_WORD_BASE = 9500
MARKS = {bytes((passages.FIRST_BLANK,)): 0, bytes((passages.SECOND_BLANK,)): 1}
MARK_PATTERN = re.compile(b"([\x01\x02])")
SCREEN_SIZE = (640, 480)

TURN_TO_PLAYER_VAS = (0x0041B40B, 0x0041B4E9, 0x0041BB56, 0x0041C1E0, 0x0041C535)
TURN_BACK_VAS = (0x0041B4C5, 0x0041BB84, 0x0041C575)
FIRST_VISIT_VAS = (0x0041B42A, 0x0041B449, 0x0041B468, 0x0041B487, 0x0041B4A6)
GREETINGS = (0x0041B517, (0x0041B50D, *PUSH_BYTE))
GREETING_SOUNDS = (0x0041B542, (0x0041B538, *PUSH_BYTE))
EXPLANATION_VAS = (0x0041C1FF, 0x0041C21E)
IDLE = (0x0041C192, (0x0041C188, *PUSH_BYTE))
PRAISE = (0x0041BB27, (0x0041BB1D, *PUSH_BYTE))
WRONG_OPENING_VA = 0x0041BB6D
WRONG_GRAMMAR = ((0x0041BBB4, WORD, 0x0041BBD8), (WORD, 0x0041BC01))
WRONG_SENSE = ((WORD, 0x0041BC3A), (0x0041BC53, WORD, 0x0041BC77))
PICK_COUNTS = {0x0041BB9E: len(WRONG_GRAMMAR), 0x0041BC17: len(WRONG_SENSE)}
STORY_FINISHED_VA = 0x0041C554
STORY_ROUNDS = progress_tables.ROUND_HANDLERS[0x00422ACD]["rounds"]
SOUND_VAS = {
    "gap_sound": 0x0041B777,
    "page_turn_sound": 0x0041A5F8,
    "drop_sound": 0x0041A628,
    "take_sound": 0x0041A638,
}
TURN_TABLE = (0x0041C2AD, bytes.fromhex("bf"), 4)
TURN_ROW_COUNT = 6
RECTS_PER_ROW = 4
RECT_FIELDS = 4


def read_table(image, resource_index):
    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    return {
        "turn_to_player": read_shared_key(image, TURN_TO_PLAYER_VAS),
        "turn_back": read_shared_key(image, TURN_BACK_VAS),
        "first_visit": [table_readers.read_key(image, address) for address in FIRST_VISIT_VAS],
        "greetings": table_readers.read_voice_run(image, GREETINGS),
        "greeting_sounds": table_readers.read_voice_run(image, GREETING_SOUNDS),
        "explanation": [table_readers.read_key(image, address) for address in EXPLANATION_VAS],
        "idle": table_readers.read_voice_run(image, IDLE),
        "praise": table_readers.read_voice_run(image, PRAISE),
        "wrong_opening": table_readers.read_key(image, WRONG_OPENING_VA),
        "wrong_grammar": read_variants(image, WRONG_GRAMMAR),
        "wrong_sense": read_variants(image, WRONG_SENSE),
        "story_finished": read_story_finished(image),
        **{name: table_readers.read_key(image, address) for name, address in SOUND_VAS.items()},
        "turn_rects": read_turn_rects(image),
        "stories": read_stories(resource_index),
    }


def read_shared_key(image, addresses):
    keys = {table_readers.read_key(image, address) for address in addresses}
    if len(keys) != 1:
        raise DataTableError(f"the owl turns with {sorted(keys)}")
    return keys.pop()


def read_variants(image, variants):
    return [
        [part if part == WORD else table_readers.read_key(image, part) for part in variant] for variant in variants
    ]


def read_story_finished(image):
    base = clip_tables.read_id(image, STORY_FINISHED_VA, clip_tables.ADD_ESI)
    return table_readers.key_run(base, table_readers.read_code_immediate(image, *STORY_ROUNDS))


def read_turn_rects(image):
    row_size = RECTS_PER_ROW * RECT_FIELDS
    first_row = table_readers.read_code_immediate(image, *TURN_TABLE) + 4 * row_size
    values = table_readers.read_int_table(image, first_row, TURN_ROW_COUNT * row_size)
    rects = [values[start : start + RECT_FIELDS] for start in range(0, len(values), RECT_FIELDS)]
    return [
        [rect for rect in rects[start : start + RECTS_PER_ROW] if any(rect)]
        for start in range(0, len(rects), RECTS_PER_ROW)
    ]


def key_numbers(resource_index, resource_id):
    numbers = {}
    for line_index, line in enumerate(texts.read_lines(resource_index[entries.TEXT][str(resource_id)])):
        numbers.setdefault(line.lower(), line_index)
    return numbers


def clip_of(numbers, key, base):
    line_index = numbers.get(key.lower())
    return "" if line_index is None else str(base + line_index)


def read_stories(resource_index):
    phrase_numbers = key_numbers(resource_index, texts.PHRASE_KEY_ID)
    word_numbers = key_numbers(resource_index, texts.SPOKEN_WORD_ID)
    stories = []
    for story_letter, resource_id in zip(STORY_LETTERS, PASSAGE_IDS, strict=True):
        story = []
        first_phrase = 1
        for page in passages.decode(resource_index[entries.PASSAGE_TABLE][str(resource_id)]):
            phrase_counts = {passage.phrase_count for passage in page}
            if len(phrase_counts) != 1:
                raise DataTableError(f"a page of story {story_letter} has {sorted(phrase_counts)} phrases")
            levels = []
            for level_letter, passage in zip(LEVEL_LETTERS, page, strict=True):
                phrases = [
                    read_phrase(raw, f"{story_letter}{first_phrase + index:02d}", level_letter, phrase_numbers)
                    for index, raw in enumerate(passage.raw.split(bytes((passages.PHRASE_BREAK,))))
                ]
                levels.append({"phrases": phrases, "choices": read_choices(passage, word_numbers)})
            story.append(levels)
            first_phrase += phrase_counts.pop()
        stories.append(story)
    return stories


def read_phrase(raw, key, level_letter, numbers):
    pieces = MARK_PATTERN.split(raw)
    if len(pieces) not in (1, 3):
        raise DataTableError(f"phrase {key} has more than one blank")
    phrase = {
        "before": pieces[0].decode(texts.ENCODING),
        "after": "",
        "blank": -1,
        "clip": clip_of(numbers, key, PHRASE_SOUND_BASE),
        "other_clip": "",
        "before_clip": "",
        "after_clip": "",
    }
    if len(pieces) == 3:
        level_key = f"{key}{level_letter}"
        phrase["after"] = pieces[2].decode(texts.ENCODING)
        phrase["blank"] = MARKS[pieces[1]]
        phrase["other_clip"] = clip_of(numbers, level_key, PHRASE_SOUND_BASE)
        phrase["before_clip"] = clip_of(numbers, f"{level_key}XA", PHRASE_SOUND_BASE)
        phrase["after_clip"] = clip_of(numbers, f"{level_key}XB", PHRASE_SOUND_BASE)
    return phrase


def read_choices(passage, numbers):
    main_choices = {}
    for choice_index, choice in enumerate(passage.choices):
        for blank, verdict in enumerate(choice.verdicts):
            if verdict == passages.RIGHT:
                main_choices.setdefault(blank, choice_index)
    main_blanks = {choice_index: blank for blank, choice_index in main_choices.items()}
    return [
        {
            "word": choice.word,
            "verdicts": list(choice.verdicts),
            "main_for": main_blanks.get(choice_index, -1),
            "clip": clip_of(numbers, choice.word, WORD_SOUND_BASE),
            "owl_clip": clip_of(numbers, choice.word, OWL_WORD_BASE),
        }
        for choice_index, choice in enumerate(passage.choices)
    ]


def pages_of(table):
    return [level for story in table["stories"] for page in story for level in page]


def resource_keys_of(table):
    lists = ("first_visit", "greetings", "greeting_sounds", "explanation", "idle", "praise", "story_finished")
    owl_clips = {table["turn_to_player"], table["turn_back"], table["wrong_opening"]}
    owl_clips.update(clip for name in lists for clip in table[name])
    owl_clips.update(part for name in ("wrong_grammar", "wrong_sense") for variant in table[name] for part in variant)
    owl_clips.discard(WORD)
    sounds = {table[name] for name in SOUND_VAS}
    words = set()
    for page in pages_of(table):
        for phrase in page["phrases"]:
            sounds |= {phrase[name] for name in ("clip", "other_clip", "before_clip", "after_clip")}
        sounds.update(choice["clip"] for choice in page["choices"])
        words.update(choice["owl_clip"] for choice in page["choices"])
    return clip_tables.merge_kinds(
        clip_tables.clip_kinds(owl_clips),
        {entries.SOUND: sounds - {""}, entries.SPEECH: words - {""}},
    )


def validate(table, resource_index):
    for row in table["turn_rects"]:
        for left, top, width, height in row:
            if min(left, top) < 0 or min(width, height) < 1:
                raise DataTableError("a page turn rectangle is empty")
            if left + width > SCREEN_SIZE[0] or top + height > SCREEN_SIZE[1]:
                raise DataTableError("a page turn rectangle leaves the screen")
    for page in pages_of(table):
        if [phrase["blank"] for phrase in page["phrases"] if phrase["blank"] >= 0] != [0, 1]:
            raise DataTableError("a passage needs its two blanks in two phrases")
        if any(not phrase["clip"] for phrase in page["phrases"]):
            raise DataTableError("a phrase has no sound")
        if sorted(choice["main_for"] for choice in page["choices"] if choice["main_for"] >= 0) != [0, 1]:
            raise DataTableError("a passage needs a main word for each blank")
        for phrase in page["phrases"]:
            if phrase["blank"] >= 0:
                right = [choice for choice in page["choices"] if choice["verdicts"][phrase["blank"]] == passages.RIGHT]
                if bool(phrase["other_clip"]) != (len(right) > 1):
                    raise DataTableError(f"a phrase with {len(right)} right words has the wrong sounds")
                for text_name, clip_name in (("before", "before_clip"), ("after", "after_clip")):
                    if bool(phrase[clip_name]) != any(letter.isalpha() for letter in phrase[text_name]):
                        raise DataTableError(f"the part {text_name} a blank has the wrong sound")
