import dataclasses

from pipeline.games.rrf.entries import PASSAGE_RECORD_COUNT, PASSAGE_RECORD_SIZE, PASSAGE_TABLE_SIZE
from pipeline.games.rrf.texts import CODE_MARK, CODE_UNDERLINE, ENCODING

LEVEL_COUNT = 3
TEXT_SIZE = 2048
SLOT_COUNT = 4
WORD_SIZE = 32
VERDICT_SIZE = 4
CHOICE_BLOCKS = ((0x1800, 0x1980), (0x19B0, 0x1B30))

FIRST_BLANK = 1
SECOND_BLANK = 2
PHRASE_BREAK = 3
RIGHT = "X"
WRONG_SENSE = "C"
WRONG_GRAMMAR = "S"
VERDICTS = frozenset((RIGHT, WRONG_SENSE, WRONG_GRAMMAR))

BLANK_LENGTH = 8
UNDERLINE_CODE = bytes((CODE_MARK, CODE_UNDERLINE, CODE_MARK))
BLANK = UNDERLINE_CODE + b"_" * BLANK_LENGTH + UNDERLINE_CODE


class PassageError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class Choice:
    word: str
    verdicts: tuple


@dataclasses.dataclass(frozen=True)
class Passage:
    raw: bytes
    choices: tuple

    @property
    def phrase_count(self):
        return self.raw.count(PHRASE_BREAK) + 1

    @property
    def blank_phrases(self):
        return tuple(self.raw[: self.raw.index(mark)].count(PHRASE_BREAK) for mark in (FIRST_BLANK, SECOND_BLANK))

    def displayed(self):
        pieces = {FIRST_BLANK: BLANK, SECOND_BLANK: BLANK, PHRASE_BREAK: b" "}
        return b"".join(pieces.get(value, bytes((value,))) for value in self.raw)


def c_string(field, label):
    end = field.find(b"\0")
    if end < 0:
        raise PassageError(f"{label} has no ending zero")
    return field[:end]


def read_choice(record, word_offset, verdict_offset, label):
    word = c_string(record[word_offset : word_offset + WORD_SIZE], label)
    if not word:
        return None
    verdicts = c_string(record[verdict_offset : verdict_offset + VERDICT_SIZE], label).decode(ENCODING)
    if len(verdicts) != 2 or not VERDICTS.issuperset(verdicts):
        raise PassageError(f"{label} has unknown verdicts")
    return Choice(word.decode(ENCODING), tuple(verdicts))


def read_passage(record, level, label):
    raw = c_string(record[level * TEXT_SIZE : (level + 1) * TEXT_SIZE], label)
    marks = [value for value in raw if value in (FIRST_BLANK, SECOND_BLANK)]
    if marks != [FIRST_BLANK, SECOND_BLANK]:
        raise PassageError(f"{label} has blanks {marks}")
    choices = []
    for word_block, verdict_block in CHOICE_BLOCKS:
        for slot in range(SLOT_COUNT):
            position = level * SLOT_COUNT + slot
            choice = read_choice(
                record,
                word_block + position * WORD_SIZE,
                verdict_block + position * VERDICT_SIZE,
                f"{label} choice {len(choices)}",
            )
            if choice:
                choices.append(choice)
    for blank_index in range(2):
        if all(choice.verdicts[blank_index] != RIGHT for choice in choices):
            raise PassageError(f"{label} has no answer for blank {blank_index}")
    return Passage(raw, tuple(choices))


def decode(payload):
    if len(payload) != PASSAGE_TABLE_SIZE:
        raise PassageError(f"passage table has {len(payload)} bytes, expected {PASSAGE_TABLE_SIZE}")
    records = []
    for record_index in range(PASSAGE_RECORD_COUNT):
        record = payload[record_index * PASSAGE_RECORD_SIZE : (record_index + 1) * PASSAGE_RECORD_SIZE]
        records.append(
            tuple(read_passage(record, level, f"record {record_index} level {level}") for level in range(LEVEL_COUNT))
        )
    return records
