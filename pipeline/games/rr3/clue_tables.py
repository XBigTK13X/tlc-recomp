import re

from pipeline.games.rr3 import table_readers, texts
from pipeline.games.rr3.table_readers import DataTableError

LEVEL_COUNT = 4
SENTENCE_COUNT = 5
GROUP_COUNT_RANGE = range(2, 6)
GROUP_SIZE_RANGE = range(1, 8)
PICTURE_COUNT = 20
MEANING_COUNT = 8
OWN_LABEL_PARTS = (6, 7)
TEXT_CONTAINER = "RR301"
FIRST_CAPTION_ID = 1144
STORY_FIRST_IDS_VA = 0x00451B88
STORY_COUNTS_VA = 0x00451BA8
PART_MEANINGS_VA = 0x00451BB8
PART_LABELS_VA = 0x00453A44
QUESTION_COLOR = 0x01
PART_COLORS = {0x0D: 0, 0x0A: 0, 0x03: 1, 0x04: 2, 0x0E: 3, 0x08: 4, 0x07: 5, 0x09: 6, 0x05: 7}
SENTENCE_END = re.compile(r"([.?!]+[\"']?)$")
UI_STRING_VAS = {
    "clue_find_part": 0x00451D95,
    "clue_wrong_first": 0x00451DAD,
    "clue_wrong_second": 0x00451DD8,
    "clue_reveal_phrase": 0x00451DF8,
    "clue_no_phrase": 0x00451E37,
    "clue_no_word": 0x00451E79,
    "clue_one_word_other": 0x00451EBA,
    "clue_one_word_others": 0x00451F11,
    "clue_many_words_other": 0x00451F6D,
    "clue_many_words_others": 0x00451FC5,
    "clue_reveal_words": 0x00452022,
    "clue_need_many": 0x00452090,
    "clue_no_picture": 0x004539C4,
    "clue_try_again": 0x004539FA,
    "clue_answer": 0x00453A17,
}


def read_text(resources, text_id):
    parsed = texts.parse_text(table_readers.blob_of(resources, "TTTT", f"{TEXT_CONTAINER}:{text_id}"))
    if parsed["shape"] != "prose":
        raise DataTableError(f"clue text {text_id} is not prose")
    return parsed["text"]


def split_story(text, label):
    words = []
    question = []
    pictures = []
    answer = []
    part = None
    for token in texts.tokenize(text):
        if token[0] == "color":
            part = token[1]
            if part != QUESTION_COLOR and part not in PART_COLORS:
                raise DataTableError(f"{label} has unknown color {part:#04x}")
        elif token[0] == "suspects" and part == QUESTION_COLOR:
            pictures = list(token[1])
        elif token[0] == "text" and part == QUESTION_COLOR:
            (answer if pictures else question).append(token[1])
        elif token[0] == "text":
            if part is None:
                raise DataTableError(f"{label} has words before the first color")
            words.extend((word, PART_COLORS[part]) for word in token[1].split())
    if any(piece.strip() for piece in answer):
        raise DataTableError(f"{label} has text after its pictures")
    return words, " ".join(question), pictures


def split_sentences(words, label):
    sentences = [[]]
    for word, part in words:
        ending = SENTENCE_END.search(word)
        tail = ending.group(1) if ending else ""
        sentences[-1].append({"text": word[: len(word) - len(tail)], "tail": tail, "part": part})
        if ending:
            sentences.append([])
    if sentences.pop() or len(sentences) != SENTENCE_COUNT:
        raise DataTableError(f"{label} does not have {SENTENCE_COUNT} whole sentences")
    return sentences


def require_groups(sentence, label):
    groups = []
    for word in sentence:
        if not groups or groups[-1][0] != word["part"]:
            groups.append([word["part"], 0])
        groups[-1][1] += 1
    parts = [part for part, _ in groups]
    if len(groups) not in GROUP_COUNT_RANGE or len(set(parts)) != len(parts):
        raise DataTableError(f"{label} has sentence parts {parts}")
    if any(size not in GROUP_SIZE_RANGE for _, size in groups):
        raise DataTableError(f"{label} has a sentence part of the wrong size")


def read_story(resources, text_id):
    label = f"clue story {text_id}"
    words, asked, pictures = split_story(read_text(resources, text_id), label)
    question, mark, answer_name = asked.partition("?")
    if not mark or not question.strip() or not answer_name.strip():
        raise DataTableError(f"{label} has no question and answer")
    if len(pictures) != 4 or any(picture >= PICTURE_COUNT for picture in pictures):
        raise DataTableError(f"{label} has pictures {pictures}")
    sentences = split_sentences(words, label)
    for sentence in sentences:
        require_groups(sentence, label)
    return {
        "text_id": text_id,
        "sentences": sentences,
        "question": question.strip() + mark,
        "answer_name": answer_name.strip(),
        "pictures": pictures,
    }


def read_tables(image, resources):
    first_ids = table_readers.read_u32_table(image, STORY_FIRST_IDS_VA, LEVEL_COUNT)
    counts = table_readers.read_u32_table(image, STORY_COUNTS_VA, LEVEL_COUNT)
    return {
        "clue_stories": [[read_story(resources, first_id + offset) for offset in range(count)] for first_id, count in zip(first_ids, counts)],
        "clue_mysteries": [read_text(resources, FIRST_CAPTION_ID + picture) for picture in range(PICTURE_COUNT)],
    }


def read_counted_string(image, address):
    text = table_readers.read_raw_string(image, address)
    texts.tokenize(text.replace("%d", "%s"))
    return text


def read_ui_strings(image):
    strings = {name: read_counted_string(image, address) for name, address in UI_STRING_VAS.items()}
    meanings = table_readers.read_pointed_strings(image, PART_MEANINGS_VA, MEANING_COUNT)
    strings.update({f"clue_part_meaning_{part}": meaning for part, meaning in enumerate(meanings)})
    labels = table_readers.read_pointed_strings(image, PART_LABELS_VA, MEANING_COUNT)
    strings.update({f"clue_part_label_{part}": labels[part] for part in OWN_LABEL_PARTS})
    return strings


def sound_keys_of(tables):
    return []
