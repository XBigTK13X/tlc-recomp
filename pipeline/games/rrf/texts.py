import dataclasses
import re

LETTER_ID = 1021
BLEND_IDS = (1121, 1122, 1123)
PHRASE_KEY_ID = 1529
SPOKEN_WORD_ID = 1530
PRICE_ID = 2199
RIDDLE_IDS = (3520, 3521)
MELODY_ID = 4520
DIALOG_MESSAGE_ID = 5030

ENCODING = "latin-1"
LINE_LIMIT = 511
TAB_STOP_LIMIT = 80

CODE_MARK = 0xFF
CODE_UNDERLINE = 2
CODE_COLOR = 3
CODE_TAB_STOPS = 4
CODE_CENTER = 5
TAB = 9
LINE_FEED = 10
CARRIAGE_RETURN = 13

UNDERLINE = "underline"
COLOR = "color"
TAB_STOPS = "tab_stops"
CENTER = "center"
CHARACTER = "character"
TAB_ADVANCE = "tab"
LINE_BREAK = "line_break"

LETTER_ROW = re.compile(r"\s*(\S+)\s+(\S)\s+(\S)\s+(\S)\s*")
BLEND_HEADER = re.compile(r"(\S+)\s+-\s*(\d+)\s+(\d+)\s+(\d+)\s*")
BLEND_GROUP_COUNT = 6
BLEND_LEVEL_COUNT = 3
BLEND_CHOICE_COUNT = 3
BLEND_LEVEL_FIELDS = 1 + BLEND_CHOICE_COUNT
BLEND_ROW_FIELDS = BLEND_LEVEL_COUNT * BLEND_LEVEL_FIELDS
BLEND_SOUND_BASE = 10000

COIN_HEADER = re.compile(r"Coin Values\s*-\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*")
PRICE_HEADER = re.compile(r"Level\s*(\d+)\s*-\s*Prices\s*(\d+)\s*x\s*(\d+)\s*")
LEVEL_MARK = "Level"
ITEM_MARK = "Item"
ITEM_COUNT = 4
PRICE_CHOICE_COUNT = 3
COIN_COUNT = 4
PRICE_SET_COUNT = 8

RIDDLE_HEADER = re.compile(r"Level\s*(\d+)\s*-\s*(\d+)\s*")
RIDDLE_NAME_LIMIT = 37
RIDDLE_RIGHT_COUNT = 10
RIDDLE_WRONG_COUNT = 6
RIDDLE_FIELD_COUNT = 3 + RIDDLE_RIGHT_COUNT + RIDDLE_WRONG_COUNT

NOTE = re.compile(r"([A-G])([12]?)")
SCALE = "CDEFGAB"


class TextError(ValueError):
    pass


@dataclasses.dataclass(frozen=True)
class LetterRow:
    word: str
    right: str
    wrong: tuple

    @property
    def position(self):
        return self.word.index(self.right)


@dataclasses.dataclass(frozen=True)
class BlendQuestion:
    word: str
    choices: tuple
    word_sound: int | None
    choice_sounds: tuple


@dataclasses.dataclass(frozen=True)
class BlendGroup:
    name: str
    levels: tuple


@dataclasses.dataclass(frozen=True)
class PriceSet:
    prices: tuple
    coins: tuple


@dataclasses.dataclass(frozen=True)
class PriceTable:
    coin_values: tuple
    levels: dict


@dataclasses.dataclass(frozen=True)
class Riddle:
    clues: tuple
    text: str
    right: tuple
    wrong: tuple


def read_lines(payload):
    text = payload.split(b"\0", 1)[0].decode(ENCODING)
    lines = re.split(r"\r\n?", text)
    if not lines[-1]:
        lines.pop()
    for line_index, line in enumerate(lines):
        if len(line) > LINE_LIMIT:
            raise TextError(f"line {line_index} has {len(line)} characters, the reader keeps {LINE_LIMIT}")
    return lines


def read_tab_stops(raw, cursor):
    stops = []
    while cursor < len(raw) and raw[cursor] != CODE_MARK and len(stops) < TAB_STOP_LIMIT:
        stops.append(int.from_bytes(raw[cursor : cursor + 2], "little"))
        cursor += 2
    return tuple(stops), cursor


def read_code(raw, start):
    if start + 1 >= len(raw):
        raise TextError(f"control code at {start} has no number")
    code = raw[start + 1]
    cursor = start + 2
    token = None
    if code == CODE_UNDERLINE:
        token = (UNDERLINE, None)
    elif code == CODE_COLOR:
        if cursor >= len(raw):
            raise TextError(f"color code at {start} has no color")
        token = (COLOR, raw[cursor] - 1)
        cursor += 1
    elif code == CODE_TAB_STOPS:
        stops, cursor = read_tab_stops(raw, cursor)
        token = (TAB_STOPS, stops)
    elif code == CODE_CENTER:
        token = (CENTER, None)
    end = raw.find(CODE_MARK, cursor)
    if end < 0:
        raise TextError(f"control code at {start} is not closed")
    return token, end + 1


def read_tokens(raw):
    raw = bytes(raw)
    tokens = []
    cursor = 0
    previous = None
    while cursor < len(raw) and raw[cursor]:
        value = raw[cursor]
        if value == CODE_MARK:
            token, cursor = read_code(raw, cursor)
            if token:
                tokens.append(token)
        else:
            cursor += 1
            if value == TAB:
                tokens.append((TAB_ADVANCE, None))
            elif value == CARRIAGE_RETURN or (value == LINE_FEED and previous != CARRIAGE_RETURN):
                tokens.append((LINE_BREAK, None))
            elif value != LINE_FEED:
                tokens.append((CHARACTER, value))
        previous = value
    return tokens


def match_row(pattern, line, label):
    match = pattern.fullmatch(line)
    if match is None:
        raise TextError(f"{label} does not match its format")
    return match


def line_at(lines, line_index, label):
    if line_index >= len(lines):
        raise TextError(f"{label}: the text ends before line {line_index}")
    return lines[line_index]


def whole_number(field, label):
    if not field.isdecimal():
        raise TextError(f"{label} is not a number")
    return int(field)


def read_letter_rows(payload):
    rows = []
    for line_index, line in enumerate(read_lines(payload)):
        if not line.strip():
            continue
        word, right, *wrong = match_row(LETTER_ROW, line, f"letter row {line_index}").groups()
        if right not in word:
            raise TextError(f"letter row {line_index}: the word lacks its letter")
        rows.append(LetterRow(word, right, tuple(wrong)))
    return rows


def blend_fields(lines, line_index, label):
    fields = line_at(lines, line_index, label).split()
    if len(fields) != BLEND_ROW_FIELDS:
        raise TextError(f"{label} line {line_index} has {len(fields)} fields, expected {BLEND_ROW_FIELDS}")
    return fields


def read_blend_question(word_fields, word_sound_fields, choice_sound_fields, level, names):
    start = level * BLEND_LEVEL_FIELDS
    choices = slice(start + 1, start + BLEND_LEVEL_FIELDS)
    if any(choice not in names for choice in word_fields[choices]):
        raise TextError("a blend choice is not a group name")
    word_sound = word_sound_fields[start]
    return BlendQuestion(
        word=word_fields[start],
        choices=tuple(names.index(choice) for choice in word_fields[choices]),
        word_sound=BLEND_SOUND_BASE + int(word_sound) if word_sound.isdecimal() else None,
        choice_sounds=tuple(
            BLEND_SOUND_BASE + whole_number(field, "blend choice sound") for field in choice_sound_fields[choices]
        ),
    )


def read_blend_groups(word_payload, word_sound_payload, choice_sound_payload):
    words, word_sounds, choice_sounds = map(read_lines, (word_payload, word_sound_payload, choice_sound_payload))
    headers = [line_index for line_index, line in enumerate(words) if line and line[0] != " "]
    if len(headers) != BLEND_GROUP_COUNT:
        raise TextError(f"{len(headers)} blend groups, expected {BLEND_GROUP_COUNT}")
    names = [words[line_index][:2] for line_index in headers]
    groups = []
    for name, header_index in zip(names, headers):
        counts = match_row(BLEND_HEADER, words[header_index], f"blend header {header_index}").groups()[1:]
        levels = []
        for level, count in enumerate(map(int, counts)):
            questions = []
            for line_index in range(header_index + 1, header_index + 1 + count):
                questions.append(
                    read_blend_question(
                        blend_fields(words, line_index, "blend words"),
                        blend_fields(word_sounds, line_index, "blend word sounds"),
                        blend_fields(choice_sounds, line_index, "blend choice sounds"),
                        level,
                        names,
                    )
                )
            levels.append(tuple(questions))
        groups.append(BlendGroup(name, tuple(levels)))
    return groups


def price_numbers(lines, line_index, skipped_fields, label):
    fields = line_at(lines, line_index, label).split()[skipped_fields:]
    if len(fields) != PRICE_SET_COUNT:
        raise TextError(f"{label} line {line_index} has {len(fields)} numbers, expected {PRICE_SET_COUNT}")
    return [whole_number(field, label) for field in fields]


def read_price_level(lines, line_index):
    price_rows = []
    for _ in range(ITEM_COUNT * PRICE_CHOICE_COUNT):
        line_index += 1
        price_rows.append(price_numbers(lines, line_index, 0, "prices"))
    coin_rows = []
    while len(coin_rows) < ITEM_COUNT * COIN_COUNT:
        line_index += 1
        line = line_at(lines, line_index, "coins")
        if line.startswith(LEVEL_MARK):
            raise TextError(f"the level before line {line_index} has too few items")
        if line.startswith(ITEM_MARK):
            for _ in range(COIN_COUNT):
                line_index += 1
                coin_rows.append(price_numbers(lines, line_index, 1, "coins"))
    sets = []
    for set_index in range(PRICE_SET_COUNT):
        prices = [row[set_index] for row in price_rows]
        coins = [row[set_index] for row in coin_rows]
        sets.append(
            PriceSet(
                prices=tuple(tuple(prices[ii : ii + PRICE_CHOICE_COUNT]) for ii in range(0, len(prices), PRICE_CHOICE_COUNT)),
                coins=tuple(tuple(coins[ii : ii + COIN_COUNT]) for ii in range(0, len(coins), COIN_COUNT)),
            )
        )
    return tuple(sets), line_index


def read_price_table(payload):
    lines = read_lines(payload)
    coin_values = tuple(map(int, match_row(COIN_HEADER, line_at(lines, 0, "coin values"), "coin values").groups()))
    levels = {}
    line_index = 1
    while line_index < len(lines):
        if lines[line_index].startswith(LEVEL_MARK):
            header = match_row(PRICE_HEADER, lines[line_index], f"price header {line_index}")
            level, set_count, row_count = map(int, header.groups())
            if (set_count, row_count) != (PRICE_SET_COUNT, ITEM_COUNT * PRICE_CHOICE_COUNT):
                raise TextError(f"level {level} declares {set_count} x {row_count} prices")
            if level in levels:
                raise TextError(f"level {level} appears twice")
            levels[level], line_index = read_price_level(lines, line_index)
        line_index += 1
    return PriceTable(coin_values, levels)


def read_clue(field, label):
    return whole_number(field, label) - 1 if field else None


def read_riddle(line, names, label):
    fields = line.split(",")
    if len(fields) != RIDDLE_FIELD_COUNT:
        raise TextError(f"{label} has {len(fields)} fields, expected {RIDDLE_FIELD_COUNT}")
    indices = tuple(names.index(field) if field in names else None for field in fields[3:])
    return Riddle(
        clues=(read_clue(fields[0], label), read_clue(fields[1], label)),
        text=fields[2],
        right=indices[:RIDDLE_RIGHT_COUNT],
        wrong=indices[RIDDLE_RIGHT_COUNT:],
    )


def read_riddles(payload, name_payload):
    lines = read_lines(payload)
    names = read_lines(name_payload)
    if len(names) != RIDDLE_NAME_LIMIT:
        raise TextError(f"{len(names)} riddle names, expected {RIDDLE_NAME_LIMIT}")
    levels = {}
    for header_index, line in enumerate(lines):
        if not line.startswith(LEVEL_MARK):
            continue
        level, count = map(int, match_row(RIDDLE_HEADER, line, f"riddle header {header_index}").groups())
        if level in levels:
            raise TextError(f"level {level} appears twice")
        levels[level] = tuple(
            read_riddle(line_at(lines, line_index, "riddles"), names, f"riddle line {line_index}")
            for line_index in range(header_index + 1, header_index + 1 + count)
        )
    return levels


def read_melodies(payload):
    melodies = []
    for line_index, line in enumerate(read_lines(payload)):
        if not line:
            continue
        fields = line.split("\t")
        if len(fields) < 2:
            raise TextError(f"melody line {line_index} has no notes")
        notes = []
        for part in fields[1].split("-"):
            letter, octave = match_row(NOTE, part, f"melody line {line_index}").groups()
            notes.append(SCALE.index(letter) + (len(SCALE) if octave == "2" else 0))
        melodies.append(tuple(notes))
    return melodies


def find_key(lines, key):
    wanted = key.lower()
    for line_index, line in enumerate(lines):
        if line.lower() == wanted:
            return line_index
    return None


def decode_all(payloads):
    return {
        "blend_groups": read_blend_groups(*(payloads[resource_id] for resource_id in BLEND_IDS)),
        "dialog_messages": read_lines(payloads[DIALOG_MESSAGE_ID]),
        "letter_rows": read_letter_rows(payloads[LETTER_ID]),
        "melodies": read_melodies(payloads[MELODY_ID]),
        "phrase_keys": read_lines(payloads[PHRASE_KEY_ID]),
        "price_table": read_price_table(payloads[PRICE_ID]),
        "riddles": read_riddles(*(payloads[resource_id] for resource_id in RIDDLE_IDS)),
        "spoken_words": read_lines(payloads[SPOKEN_WORD_ID]),
    }
