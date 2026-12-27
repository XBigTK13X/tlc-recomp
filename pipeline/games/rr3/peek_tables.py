import re

from pipeline.games.rr3 import table_readers, texts
from pipeline.games.rr3.table_readers import DataTableError

LEVEL_COUNT = 4
SENTENCE_COUNT = 5
ORDER_QUESTION_COUNT = 4
WRONG_COUNT = 2
RECORD_SENTENCES = (range(0, 5), (0, 0, 1, 1), (2, 2, 3, 3, 4, 4))
PART_COUNT = 8
CARTOON_RANGE = range(1, 11)
SET_LETTERS = "MTBA"
PAIRED_SET = SET_LETTERS.index("A")
TEXT_CONTAINER = "RR302"
SENTENCE_VOICE_CONTAINERS = ("SNEAK1", "SNEAK2", "SNEAK2", "SNEAK3")
SENTENCE_VOICE_FIRST_IDS_VA = 0x00453574
STORY_FIRST_IDS_VA = 0x00453584
STORY_COUNTS_VA = 0x00453594
CARTOON_PAIRS_VA = 0x004535F4
PART_LABELS_VA = 0x00453550
SEGMENT_MARK = re.compile(r"\xff\x06([A-Za-z]+)\xff")
CONTROL = re.compile(r"\xff[^\xff]*\xff")
CARTOON_HEADER = re.compile(r"([A-Za-z])[^\r]([0-9]+)[\r\n ]*")
TRAILING = "\r\n "
UI_STRING_VAS = {
    "peek_order_separator": 0x004537B1,
    "peek_find_order": 0x004537B7,
    "peek_finish_story": 0x004537E0,
    "peek_chosen_order": 0x0045382B,
    "peek_correct_order": 0x0045385E,
    "peek_wrong_order": 0x0045388B,
    "peek_no_who": 0x004538DA,
    "peek_no_verb": 0x0045391D,
    "peek_correct_sentence": 0x00453960,
}


def read_records(resources, text_id):
    parsed = texts.parse_text(table_readers.blob_of(resources, "TTTT", f"{TEXT_CONTAINER}:{text_id}"))
    if parsed["shape"] != "records" or len(parsed["records"]) != len(RECORD_SENTENCES):
        raise DataTableError(f"peek story {text_id} does not have {len(RECORD_SENTENCES)} records")
    return [record["text"] for record in parsed["records"]]


def split_segments(record, expected, label):
    pieces = SEGMENT_MARK.split(record)
    segments = []
    for letters, text in zip(pieces[1::2], pieces[2::2]):
        if any(letter.upper() not in texts.SENTENCE_PARTS for letter in letters) or not text.rstrip(TRAILING):
            raise DataTableError(f"{label} has a bad sentence")
        segments.append({"text": text.rstrip(TRAILING), "parts": [texts.SENTENCE_PARTS.index(letter.upper()) for letter in letters]})
    if len(segments) != expected:
        raise DataTableError(f"{label} has {len(segments)} sentences in a record of {expected}")
    return pieces[0], segments


def read_story(resources, text_id):
    label = f"peek story {text_id}"
    records = read_records(resources, text_id)
    (lead, sentences), (header, first_wrong), (tail_lead, last_wrong) = (
        split_segments(record, len(owners), label) for record, owners in zip(records, RECORD_SENTENCES)
    )
    cartoon = CARTOON_HEADER.fullmatch(header)
    if lead or tail_lead or not cartoon or cartoon.group(1) not in SET_LETTERS or int(cartoon.group(2)) not in CARTOON_RANGE:
        raise DataTableError(f"{label} has a bad header")
    versions = first_wrong + last_wrong
    wrong = [versions[first : first + WRONG_COUNT] for first in range(0, len(versions), WRONG_COUNT)]
    for sentence, others in zip(sentences[:ORDER_QUESTION_COUNT], wrong):
        if any(other["parts"] == sentence["parts"] for other in others):
            raise DataTableError(f"{label} has a wrong version in the right order")
    return {
        "text_id": text_id,
        "story_text": CONTROL.sub("", records[0]).rstrip(TRAILING),
        "set": SET_LETTERS.index(cartoon.group(1)),
        "cartoon": int(cartoon.group(2)),
        "sentences": sentences,
        "wrong": wrong,
    }


def read_tables(image, resources):
    first_ids = table_readers.read_u32_table(image, STORY_FIRST_IDS_VA, LEVEL_COUNT)
    counts = table_readers.read_u32_table(image, STORY_COUNTS_VA, LEVEL_COUNT)
    levels = [[read_story(resources, first_id + offset) for offset in range(count)] for first_id, count in zip(first_ids, counts)]
    pairs = table_readers.read_u32_table(image, CARTOON_PAIRS_VA, len(CARTOON_RANGE) * 2)
    for level in levels:
        for story in level:
            if story["set"] == PAIRED_SET and not pairs[(story["cartoon"] - 1) * 2]:
                raise DataTableError(f"peek story {story['text_id']} uses an empty cartoon")
    return {
        "peek_stories": levels,
        "peek_sentence_voice_first_ids": table_readers.read_u32_table(image, SENTENCE_VOICE_FIRST_IDS_VA, LEVEL_COUNT),
    }


def read_ui_strings(image):
    strings = {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}
    labels = table_readers.read_pointed_strings(image, PART_LABELS_VA, PART_COUNT)
    strings.update({f"peek_part_label_{part}": label for part, label in enumerate(labels)})
    return strings


def sound_keys_of(tables):
    keys = []
    for container, first_id, level in zip(SENTENCE_VOICE_CONTAINERS, tables["peek_sentence_voice_first_ids"], tables["peek_stories"]):
        keys.extend(f"{container}:{first_id + clip}" for clip in range(len(level) * SENTENCE_COUNT))
    return keys
