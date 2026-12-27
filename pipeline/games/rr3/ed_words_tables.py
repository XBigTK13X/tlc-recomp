from pipeline.games.rr3 import table_readers, texts
from pipeline.games.rr3.table_readers import DataTableError

LEVEL_COUNT = 4
SENTENCE_COUNT = 5
LINES_PER_SENTENCE = 3
PART_COUNT = 8
TEXT_CONTAINER = "RR300"
STORY_FIRST_IDS_VA = 0x004514FC
STORY_COUNTS_VA = 0x0045150C
BOX_LABELS_VA = 0x0045151C
PLACEHOLDER = "%s"
TRAILING = "\r\n "
UI_STRING_VAS = {
    "ed_words_type_own": 0x004516B2,
    "ed_words_has_part": 0x004516CB,
    "ed_words_wrong_part": 0x00451705,
    "ed_words_needs_other": 0x00451753,
    "ed_words_needs_place": 0x0045179C,
    "ed_words_needs_time": 0x004517E5,
    "ed_words_needs_way": 0x00451830,
    "ed_words_needs_reason": 0x0045187F,
    "ed_words_needs_part": 0x004518C1,
}


def read_sentence(lines, label):
    letters, *phrases = lines
    parts = [texts.SENTENCE_PARTS.find(letter) for letter in letters.upper()]
    if len(parts) != LINES_PER_SENTENCE or -1 in parts or len(set(parts)) != len(parts):
        raise DataTableError(f"{label} does not offer {LINES_PER_SENTENCE} different sentence parts")
    if any(not phrase.strip() or "\xff" in phrase for phrase in phrases):
        raise DataTableError(f"{label} has a bad phrase")
    return {"parts": parts, "phrases": phrases}


def read_story(resources, text_id):
    label = f"ed words story {text_id}"
    parsed = texts.parse_text(table_readers.blob_of(resources, "TTTT", f"{TEXT_CONTAINER}:{text_id}"))
    if parsed["shape"] != "records" or len(parsed["records"]) != 2:
        raise DataTableError(f"{label} is not a template and a phrase list")
    template, listing = (record["text"].rstrip(TRAILING) for record in parsed["records"])
    if template.count(PLACEHOLDER) != SENTENCE_COUNT or "\xff" in template:
        raise DataTableError(f"{label} has a bad template")
    lines = listing.split("\r")
    if len(lines) != SENTENCE_COUNT * LINES_PER_SENTENCE:
        raise DataTableError(f"{label} has {len(lines)} phrase lines")
    sentences = [read_sentence(lines[first : first + LINES_PER_SENTENCE], label) for first in range(0, len(lines), LINES_PER_SENTENCE)]
    return {"text_id": text_id, "template": template, "sentences": sentences}


def read_tables(image, resources):
    first_ids = table_readers.read_u32_table(image, STORY_FIRST_IDS_VA, LEVEL_COUNT)
    counts = table_readers.read_u32_table(image, STORY_COUNTS_VA, LEVEL_COUNT)
    return {"ed_words_stories": [[read_story(resources, first_id + offset) for offset in range(count)] for first_id, count in zip(first_ids, counts)]}


def read_ui_strings(image):
    strings = {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}
    labels = table_readers.read_pointed_strings(image, BOX_LABELS_VA, PART_COUNT)
    strings.update({f"ed_words_box_label_{part}": label for part, label in enumerate(labels)})
    return strings


def sound_keys_of(tables):
    return []
