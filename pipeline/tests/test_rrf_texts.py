import collections
import os

import pytest

from pipeline.games.rrf import entries, extract, passages, texts
from pipeline.games.rrf.passages import PassageError
from pipeline.games.rrf.texts import TextError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")

LINE_COUNTS = {"dialog_messages": 2, "phrase_keys": 644}
SPOKEN_WORD_COUNT = 332
RIDDLE_COUNTS = {1: 7, 2: 16, 3: 20}
VERDICT_COUNT = 673

LETTERS = [(texts.CHARACTER, value) for value in b"ab"]


def joined(lines):
    return "\r\n".join(lines).encode("latin-1") + b"\r\n"


def test_lines_end_like_the_reader():
    assert texts.read_lines(b"one\r\n\r\ntwo\rthree\nmore\r\n") == ["one", "", "two", "three\nmore"]
    assert texts.read_lines(b"one\r\nlast\0junk") == ["one", "last"]
    assert texts.read_lines(b"") == []


def test_long_line_fails():
    assert len(texts.read_lines(b"a" * texts.LINE_LIMIT)[0]) == texts.LINE_LIMIT
    with pytest.raises(TextError, match="keeps 511"):
        texts.read_lines(b"a" * (texts.LINE_LIMIT + 1))


@pytest.mark.parametrize(
    "code, token",
    [
        (b"\xff\x02\xff", (texts.UNDERLINE, None)),
        (b"\xff\x03\x84\xff", (texts.COLOR, 0x83)),
        (b"\xff\x03\xff\xff", (texts.COLOR, 0xFE)),
        (b"\xff\x04\x20\x00\x2c\x01\xff", (texts.TAB_STOPS, (32, 300))),
        (b"\xff\x04\xff", (texts.TAB_STOPS, ())),
        (b"\xff\x05\xff", (texts.CENTER, None)),
        (b"\xff\x02skipped\xff", (texts.UNDERLINE, None)),
        (b"\t", (texts.TAB_ADVANCE, None)),
        (b"\r\n", (texts.LINE_BREAK, None)),
        (b"\r", (texts.LINE_BREAK, None)),
        (b"\n", (texts.LINE_BREAK, None)),
    ],
)
def test_control_codes(code, token):
    assert texts.read_tokens(b"a" + code + b"b") == [LETTERS[0], token, LETTERS[1]]


def test_unknown_code_is_skipped_and_zero_ends():
    assert texts.read_tokens(b"a\xff\x09xyz\xffb\0c") == LETTERS


def test_two_breaks_make_two_lines():
    assert texts.read_tokens(b"\r\n\r\n") == [(texts.LINE_BREAK, None)] * 2


@pytest.mark.parametrize("raw", [b"a\xff", b"a\xff\x02", b"a\xff\x03", b"a\xff\x04\x20\x00"])
def test_open_control_code_fails(raw):
    with pytest.raises(TextError):
        texts.read_tokens(raw)


def test_letter_rows():
    rows = texts.read_letter_rows(joined(["zazu    u    o  i", ""]))
    assert rows == [texts.LetterRow("zazu", "u", ("o", "i"))]
    assert rows[0].position == 3


@pytest.mark.parametrize("line", ["zazu u o", "zazu x o i"])
def test_malformed_letter_row_fails(line):
    with pytest.raises(TextError):
        texts.read_letter_rows(joined([line]))


BLEND_NAMES = ["qa", "qb", "qc", "qd", "qe", "qf"]


def blend_texts(word_row=None, sound_row=None, choice_row=None):
    word_row = word_row or "  one qa qb qc  two qc qa qb  - - - -"
    sound_row = sound_row or "  7 qa qb qc  - qc qa qb  - - - -"
    choice_row = choice_row or "  one 1 2 3  two 4 5 6  - - - -"
    tables = []
    for row in (word_row, sound_row, choice_row):
        lines = []
        for name in BLEND_NAMES:
            lines += [f"{name} - 1 1 0 ", row, ""]
        tables.append(joined(lines))
    return tables


def test_blend_groups():
    groups = texts.read_blend_groups(*blend_texts())
    assert [group.name for group in groups] == BLEND_NAMES
    first, second, third = groups[0].levels
    assert first == (texts.BlendQuestion("one", (0, 1, 2), 10007, (10001, 10002, 10003)),)
    assert second == (texts.BlendQuestion("two", (2, 0, 1), None, (10004, 10005, 10006)),)
    assert third == ()


@pytest.mark.parametrize(
    "rows",
    [
        {"word_row": "  one qa qb qc"},
        {"word_row": "  one qa qb zz  two qc qa qb  - - - -"},
        {"choice_row": "  one 1 2 x  two 4 5 6  - - - -"},
    ],
)
def test_malformed_blend_fails(rows):
    with pytest.raises(TextError):
        texts.read_blend_groups(*blend_texts(**rows))


def price_lines(level=1, sets=8, items=4):
    lines = [f"Level {level} - Prices {sets} x 12\t"]
    lines += [" ".join(str(row * 10 + column) for column in range(8)) for row in range(12)]
    lines.append("Heading")
    for item in range(items):
        lines += [f"Item {item + 1}  "]
        lines += [f"  coin {' '.join(str(item * 40 + coin * 10 + column) for column in range(8))}" for coin in range(4)]
        lines.append("")
    return lines


def test_price_table():
    table = texts.read_price_table(joined(["Coin Values - 1, 2, 3, 4", ""] + price_lines(1) + price_lines(3)))
    assert table.coin_values == (1, 2, 3, 4)
    assert sorted(table.levels) == [1, 3]
    assert len(table.levels[1]) == 8
    chosen = table.levels[3][5]
    assert chosen.prices == ((5, 15, 25), (35, 45, 55), (65, 75, 85), (95, 105, 115))
    assert chosen.coins[1] == (45, 55, 65, 75)


@pytest.mark.parametrize(
    "lines",
    [
        ["Coins"],
        ["Coin Values - 1, 2, 3, 4"] + price_lines(sets=7),
        ["Coin Values - 1, 2, 3, 4"] + price_lines(items=3),
        ["Coin Values - 1, 2, 3, 4"] + price_lines(items=3) + price_lines(2),
        ["Coin Values - 1, 2, 3, 4"] + price_lines() + price_lines(),
    ],
)
def test_malformed_price_table_fails(lines):
    with pytest.raises(TextError):
        texts.read_price_table(joined(lines))


RIDDLE_NAMES = joined([f"name{ii}" for ii in range(36)] + ["name0"])


def test_riddles():
    names = [f"name{ii}" for ii in range(8)] + ["", "nobody"] + [f"name{ii}" for ii in range(20, 26)]
    lines = ["Level 2 - 1", "5,,does," + ",".join(names), "", "Level 3 - 1", "5,9,does," + ",".join(names)]
    levels = texts.read_riddles(joined(lines), RIDDLE_NAMES)
    assert levels[2][0].clues == (4, None)
    assert levels[2][0].text == "does"
    assert levels[2][0].right == (0, 1, 2, 3, 4, 5, 6, 7, None, None)
    assert levels[2][0].wrong == (20, 21, 22, 23, 24, 25)
    assert levels[3][0].clues == (4, 8)


@pytest.mark.parametrize("lines", [["Level 1 - 1", "5,,does,name1"], ["Level 1 - 1"], ["Level 1"]])
def test_malformed_riddles_fail(lines):
    with pytest.raises(TextError):
        texts.read_riddles(joined(lines), RIDDLE_NAMES)


def test_melodies():
    payload = joined(["Tune\tC-D1-B-C2-A2\tC\t\t", "Tune\tG", ""])
    assert texts.read_melodies(payload) == [(0, 1, 6, 7, 12), (4,)]


@pytest.mark.parametrize("line", ["Tune", "Tune\tC-H", "Tune\t"])
def test_malformed_melody_fails(line):
    with pytest.raises(TextError):
        texts.read_melodies(joined([line]))


def test_keys_match_whole_and_ignore_case():
    assert texts.find_key(["ONE", "ONETWO"], "onetwo") == 1
    assert texts.find_key(["ONE"], "on") is None


PASSAGE_TEXT = b"A\x03\nb \x01 c\x03d \x02."
CHOICES = [(0, b"up", b"XS"), (2, b"on", b"CX"), (7, b"at", b"SC")]


def passage_table(raw=PASSAGE_TEXT, choices=CHOICES):
    record = bytearray(entries.PASSAGE_RECORD_SIZE)
    for level in range(passages.LEVEL_COUNT):
        text_start = level * passages.TEXT_SIZE
        record[text_start : text_start + len(raw)] = raw
        for slot, word, verdicts in choices:
            word_block, verdict_block = passages.CHOICE_BLOCKS[slot // 4]
            word_start = word_block + (level * 4 + slot % 4) * passages.WORD_SIZE
            verdict_start = verdict_block + (level * 4 + slot % 4) * passages.VERDICT_SIZE
            record[word_start : word_start + len(word)] = word
            record[verdict_start : verdict_start + len(verdicts)] = verdicts
    return bytes(record) * entries.PASSAGE_RECORD_COUNT


def test_passages():
    records = passages.decode(passage_table())
    assert [len(record) for record in records] == [3] * 4
    passage = records[3][2]
    assert passage.phrase_count == 3
    assert passage.blank_phrases == (1, 2)
    assert [(choice.word, choice.verdicts) for choice in passage.choices] == [
        ("up", ("X", "S")),
        ("on", ("C", "X")),
        ("at", ("S", "C")),
    ]
    blank = b"\xff\x02\xff________\xff\x02\xff"
    assert passage.displayed() == b"A \nb " + blank + b" c d " + blank + b"."
    kinds = collections.Counter(kind for kind, _ in texts.read_tokens(passage.displayed()))
    assert kinds[texts.UNDERLINE] == 4


@pytest.mark.parametrize(
    "changes",
    [
        {"raw": b"no blanks"},
        {"raw": b"\x02 then \x01"},
        {"raw": b"a" * passages.TEXT_SIZE},
        {"choices": [(0, b"up", b"XS")]},
        {"choices": CHOICES + [(1, b"in", b"QX")]},
        {"choices": CHOICES + [(1, b"a" * passages.WORD_SIZE, b"SS")]},
    ],
)
def test_malformed_passages_fail(changes):
    with pytest.raises(PassageError):
        passages.decode(passage_table(**changes))


def test_passage_table_size():
    with pytest.raises(PassageError, match="expected"):
        passages.decode(passage_table()[:-1])


@pytest.fixture(scope="module")
def retail():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    found = collections.defaultdict(dict)
    for container_name, container in extract.load(RRF_RETAIL_ROOT)["entries"].items():
        for resource_id, entry in entries.decode_container(container, container_name).items():
            found[entry["kind"]][resource_id] = entry["payload"]
    return found


def test_retail_tables(retail):
    tables = texts.decode_all(retail[entries.TEXT])
    assert len(retail[entries.TEXT]) == 11
    for name, count in LINE_COUNTS.items():
        assert len(tables[name]) == count
    assert len([word for word in tables["spoken_words"] if word]) == SPOKEN_WORD_COUNT
    assert len(tables["letter_rows"]) == 22
    assert [[len(level) for level in group.levels] for group in tables["blend_groups"]] == [[2, 2, 2]] * 5 + [[4, 4, 3]]
    assert {level: len(sets) for level, sets in tables["price_table"].levels.items()} == {1: 8, 2: 8, 3: 8}
    assert {level: len(rows) for level, rows in tables["riddles"].items()} == RIDDLE_COUNTS
    assert len(tables["melodies"]) == 40
    assert max(map(max, tables["melodies"])) == 7


def test_retail_riddles_can_be_dealt(retail):
    for rows in texts.decode_all(retail[entries.TEXT])["riddles"].values():
        for riddle in rows:
            right = set(riddle.right) - {None}
            assert len(right) >= 4
            assert len(set(riddle.wrong) - {None} - right) >= 3


def test_retail_passages(retail):
    tables = [passages.decode(payload) for _, payload in sorted(retail[entries.PASSAGE_TABLE].items())]
    assert len(tables) == 8
    found = [passage for table in tables for record in table for passage in record]
    assert len(found) == 96
    assert sum(len(passage.choices) for passage in found) == VERDICT_COUNT


def test_retail_phrases_are_voiced(retail):
    keys = set(texts.decode_all(retail[entries.TEXT])["phrase_keys"])
    for table_index, (_, payload) in enumerate(sorted(retail[entries.PASSAGE_TABLE].items())):
        records = passages.decode(payload)
        for level in range(passages.LEVEL_COUNT):
            phrase_number = 0
            for record in records:
                for phrase_index in range(record[level].phrase_count):
                    phrase_number += 1
                    base = f"{chr(65 + table_index)}{phrase_number:02d}"
                    full = f"{base}{chr(65 + level)}"
                    if phrase_index in record[level].blank_phrases:
                        assert {f"{full}XA", f"{full}XB"} & keys
                    else:
                        assert {base, full} & keys
