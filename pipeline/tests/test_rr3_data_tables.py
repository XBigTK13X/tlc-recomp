import contextlib
import io
import os
import struct

import pytest

from pipeline.games.rr3 import clue_tables, data_tables, ed_words_tables, extract, peek_tables, scoop_tables, shell_resources, shell_tables, table_readers
from pipeline.games.rr3.table_readers import SENTENCE_PART_KEYS, DataTableError
from pipeline.tlc.pe_image import PeImage

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d")
RR3_EXE = os.path.join(RR3_RETAIL_ROOT, "RR3WIN32", "RR3WIN.EXE")

IMAGE_BASE = 0x00400000
DATA_RVA = 0x00050000
DATA_SIZE = 0x6000
RAW_POINTER = 0x200
PE_OFFSET = 0x40
OPTIONAL_HEADER_SIZE = 96
STRING_POOL_VA = 0x00454000
SECTOR = 512
PART_COUNTS = (4, 4, 5, 6)
CLUE_STRING_COUNT = 25
PEEK_STRING_COUNT = 17
ED_WORDS_STRING_COUNT = 17


def build_image(writes):
    data = bytearray(RAW_POINTER + DATA_SIZE)
    data[0:2] = b"MZ"
    struct.pack_into("<I", data, 0x3C, PE_OFFSET)
    data[PE_OFFSET:PE_OFFSET + 4] = b"PE\x00\x00"
    struct.pack_into("<H", data, PE_OFFSET + 6, 1)
    struct.pack_into("<H", data, PE_OFFSET + 20, OPTIONAL_HEADER_SIZE)
    struct.pack_into("<I", data, PE_OFFSET + 24 + 28, IMAGE_BASE)
    entry = PE_OFFSET + 24 + OPTIONAL_HEADER_SIZE
    data[entry:entry + 8] = b"DATA\x00\x00\x00\x00"
    struct.pack_into("<IIII", data, entry + 8, DATA_SIZE, DATA_RVA, DATA_SIZE, RAW_POINTER)
    for virtual_address, payload in writes.items():
        offset = RAW_POINTER + virtual_address - IMAGE_BASE - DATA_RVA
        data[offset:offset + len(payload)] = payload
    return PeImage(bytes(data))


def u32s(values):
    return struct.pack(f"<{len(values)}I", *values)


def padded(payload):
    return payload + bytes(-len(payload) % SECTOR)


def phrase_blob(phrases):
    offsets = []
    body = b""
    for phrase in phrases:
        offsets.append(len(phrases) * 2 + len(body))
        body += phrase.encode("latin-1") + b"\x00"
    return padded(struct.pack(f"<{len(offsets)}H", *offsets) + body)


def bank_blob(sound_ids):
    return padded(struct.pack(f"<{len(sound_ids) + 1}H", len(sound_ids), *sound_ids))


def build_writes():
    writes = {}
    pool = bytearray()

    def add_string(text):
        pointer = STRING_POOL_VA + len(pool)
        pool.extend(text.encode("latin-1") + b"\x00")
        return pointer

    writes[scoop_tables.PART_COUNTS_VA] = u32s(PART_COUNTS)
    banks = [1000 * (level + 1) + part if part < PART_COUNTS[level] else 0 for level in range(4) for part in range(6)]
    writes[scoop_tables.VOICE_BANKS_VA] = u32s(banks)
    writes[scoop_tables.STORY_FIRST_IDS_VA] = u32s([10, 20, 30, 40])
    writes[scoop_tables.STORY_COUNTS_VA] = u32s([2, 1, 1, 1])
    labels = [add_string(f"label {ii}") for ii in range(len(SENTENCE_PART_KEYS))]
    writes[scoop_tables.PART_LABELS_VA] = u32s(labels)
    for kind, address in scoop_tables.CLAUSE_VAS.items():
        writes[address] = u32s([add_string(f"{kind} {ii}") for ii in range(6)])
    for index, address in enumerate(scoop_tables.FEEDBACK_VOICE_VAS.values()):
        writes[address] = u32s([500 + index * 10 + part for part in range(6)])
    for name, address in scoop_tables.TEMPLATE_VAS.items():
        writes[address] = f"{name} %s %s".encode("latin-1") + b"\x00"
    for name, address in shell_tables.UI_STRING_VAS.items():
        writes[address] = name.encode("latin-1") + b"\x00"
    for name, address in shell_tables.RAW_STRING_VAS.items():
        writes[address] = f"{name} %d".encode("latin-1") + b"\x00"
    writes[shell_tables.UI_STRING_VAS["press_byline"]] = b"by %s\x00"
    writes[shell_tables.RAW_STRING_VAS["press_copyright"]] = b"\xa9\x00"
    for prefix, (address, count) in shell_tables.POINTED_STRING_VAS.items():
        writes[address] = u32s([add_string(f"{prefix} {ii}") for ii in range(count)])
    writes[clue_tables.STORY_FIRST_IDS_VA] = u32s([50, 60, 70, 80])
    writes[clue_tables.STORY_COUNTS_VA] = u32s([2, 1, 1, 1])
    writes[clue_tables.PART_MEANINGS_VA] = u32s([add_string(f"meaning {ii}") for ii in range(clue_tables.MEANING_COUNT)])
    for name, address in clue_tables.UI_STRING_VAS.items():
        writes[address] = f"{name} %d".encode("latin-1") + b"\x00"
    writes[peek_tables.STORY_FIRST_IDS_VA] = u32s([90, 100, 110, 120])
    writes[peek_tables.STORY_COUNTS_VA] = u32s([2, 1, 1, 1])
    writes[peek_tables.SENTENCE_VOICE_FIRST_IDS_VA] = u32s([600, 700, 800, 900])
    writes[peek_tables.CARTOON_PAIRS_VA] = u32s([1] * 20)
    for address in peek_tables.UI_STRING_VAS.values():
        writes[address] = b"p\x00"
    writes[peek_tables.PART_LABELS_VA] = u32s([add_string(f"peek {ii}") for ii in range(peek_tables.PART_COUNT)])
    writes[ed_words_tables.STORY_FIRST_IDS_VA] = u32s([130, 140, 150, 160])
    writes[ed_words_tables.STORY_COUNTS_VA] = u32s([2, 1, 1, 1])
    for address in ed_words_tables.UI_STRING_VAS.values():
        writes[address] = b"e\x00"
    writes[ed_words_tables.BOX_LABELS_VA] = u32s([add_string(f"box {ii}") for ii in range(ed_words_tables.PART_COUNT)])
    writes[STRING_POOL_VA] = bytes(pool)
    return writes


def color(code):
    return b"\xff\x03" + bytes([code]) + b"\xff"


def clue_story_blob(sentence_count=5):
    sentence = color(0x0A) + b"Zib vosk " + color(0x03) + b'tand "mib."  '
    ending = b"\r\r" + color(0x01) + b"Quib dax?\rVosk Wug.\xff\x06S=3,1,4,19\xff\r"
    return padded(b"\xff\x06s=7,7,7,7\xff" + sentence * sentence_count + ending + b"\x00")


def peek_sentence(letters, text):
    return b"\xff\x06" + letters + b"\xff" + text + b" \r"


def record_blob(records):
    position = 2 * (len(records) + 1) + 2
    offsets = []
    body = b""
    for record in records:
        offsets.append(position + len(body) - 2)
        body += b"T\x00" + record + b"\x00"
    offsets.append(position + len(body))
    return padded(struct.pack(f"<{len(offsets)}H", *offsets) + b"\x01\x03" + body)


def peek_story_blob(header=b"Ax3\r", wrong_letters=b"DT"):
    correct = b"".join(peek_sentence(b"TD", f"Zib {ii}.".encode("latin-1")) for ii in range(5))
    wrong = [peek_sentence(wrong_letters, f"Vosk {ii}.".encode("latin-1")) for ii in range(10)]
    return record_blob([correct, header + b"".join(wrong[:4]), b"".join(wrong[4:])])


def build_resources():
    resources = {"FFFF": {}, "SNDB": {}, "TTTT": {}, "WAVX": {}}
    for level, part_count in enumerate(PART_COUNTS):
        for part in range(part_count):
            bank_id = 1000 * (level + 1) + part
            sound_ids = [bank_id, bank_id + 100, bank_id + 200]
            resources["FFFF"][f"RR300:{level * 6 + part + 36}"] = phrase_blob(["one", "two"])
            resources["SNDB"][f"LEVEL{level + 1}:{bank_id}"] = bank_blob(sound_ids)
            for sound_id in sound_ids:
                resources["WAVX"][f"LEVEL{level + 1}:{sound_id}"] = b""
    for text_id in (10, 11, 20, 30, 40):
        resources["TTTT"][f"RR300:{text_id}"] = padded(b"story %s\x00")
    for text_id in (130, 131, 140, 150, 160):
        resources["TTTT"][f"RR300:{text_id}"] = ed_words_story_blob()
    for text_id in (50, 51, 60, 70, 80):
        resources["TTTT"][f"RR301:{text_id}"] = clue_story_blob()
    for picture in range(clue_tables.PICTURE_COUNT):
        resources["TTTT"][f"RR301:{clue_tables.FIRST_CAPTION_ID + picture}"] = padded(f"caption {picture}".encode("latin-1") + b"\x00")
    for text_id in (90, 91, 100, 110, 120):
        resources["TTTT"][f"RR302:{text_id}"] = peek_story_blob()
    for container, first_id, count in (("SNEAK1", 600, 10), ("SNEAK2", 700, 5), ("SNEAK2", 800, 5), ("SNEAK3", 900, 5)):
        for clip in range(count):
            resources["WAVX"][f"{container}:{first_id + clip}"] = b""
    for index in range(3):
        for part in range(6):
            resources["WAVX"][f"SCOOPWHO:{500 + index * 10 + part}"] = b""
    return resources


def test_build_tables_from_synthetic_inputs():
    resources = build_resources()
    tables = data_tables.build_tables(build_image(build_writes()), resources)
    data_tables.validate_against_resources(tables, resources)

    assert [len(level["parts"]) for level in tables["scoop_levels"]] == list(PART_COUNTS)
    first_part = tables["scoop_levels"][1]["parts"][0]
    assert first_part == {"part": "who_what", "phrases": [{"text": "one", "sound_id": 2000}, {"text": "two", "sound_id": 2100}]}
    assert [[story["text_id"] for story in level] for level in tables["scoop_stories"]] == [[10, 11], [20], [30], [40]]
    assert tables["scoop_feedback_voices"]["belongs_to_part"] == [510, 511, 512, 513, 514, 515]
    assert tables["ui_strings"]["sentence_part_do_what"] == "label 7"
    assert tables["ui_strings"]["scoop_clause_is_why"] == "is 5"
    assert len(tables["ui_strings"]) == 8 + 12 + 3 + CLUE_STRING_COUNT + PEEK_STRING_COUNT + ED_WORDS_STRING_COUNT + shell_tables.string_key_count()



def test_clue_stories_are_split():
    tables = data_tables.build_tables(build_image(build_writes()), build_resources())

    assert [[story["text_id"] for story in level] for level in tables["clue_stories"]] == [[50, 51], [60], [70], [80]]
    story = tables["clue_stories"][0][0]
    assert len(story["sentences"]) == 5
    assert [(word["text"], word["tail"], word["part"]) for word in story["sentences"][4]] == [("Zib", "", 0), ("vosk", "", 0), ("tand", "", 1), ('"mib', '."', 1)]
    assert (story["question"], story["answer_name"], story["pictures"]) == ("Quib dax?", "Vosk Wug.", [3, 1, 4, 19])
    assert len(tables["clue_mysteries"]) == clue_tables.PICTURE_COUNT


def test_clue_story_with_missing_sentence_is_rejected():
    resources = build_resources()
    resources["TTTT"]["RR301:50"] = clue_story_blob(sentence_count=4)

    with pytest.raises(DataTableError):
        clue_tables.read_tables(build_image(build_writes()), resources)


def test_peek_stories_are_split():
    tables = data_tables.build_tables(build_image(build_writes()), build_resources())

    assert [[story["text_id"] for story in level] for level in tables["peek_stories"]] == [[90, 91], [100], [110], [120]]
    story = tables["peek_stories"][0][0]
    assert (story["set"], story["cartoon"]) == (3, 3)
    assert story["story_text"] == " \r".join(f"Zib {ii}." for ii in range(5))
    assert story["sentences"][4] == {"text": "Zib 4.", "parts": [0, 1]}
    assert [[other["text"] for other in others] for others in story["wrong"]] == [[f"Vosk {ii}.", f"Vosk {ii + 1}."] for ii in range(0, 10, 2)]


@pytest.mark.parametrize("story", [{"header": b"Qx3\r"}, {"wrong_letters": b"TD"}])
def test_bad_peek_story_is_rejected(story):
    resources = build_resources()
    resources["TTTT"]["RR302:90"] = peek_story_blob(**story)

    with pytest.raises(DataTableError):
        peek_tables.read_tables(build_image(build_writes()), resources)


def ed_words_story_blob(letters=b"ndt", blanks=5):
    template = b" ".join([b"Zib %s."] * blanks) + b"\r"
    listing = (letters + b"\rmib\rvosk wug\r") * 5
    return record_blob([template, listing])


def test_ed_words_story_is_split_into_blanks():
    resources = build_resources()
    resources["TTTT"]["RR300:130"] = ed_words_story_blob()

    story = data_tables.build_tables(build_image(build_writes()), resources)["ed_words_stories"][0][0]

    assert story["template"] == " ".join(["Zib %s."] * 5)
    assert story["sentences"] == [{"parts": [3, 1, 0], "phrases": ["mib", "vosk wug"]}] * 5


@pytest.mark.parametrize("story", [{"letters": b"nnt"}, {"letters": b"ndq"}, {"blanks": 4}])
def test_bad_ed_words_story_is_rejected(story):
    resources = build_resources()
    resources["TTTT"]["RR300:130"] = ed_words_story_blob(**story)

    with pytest.raises(DataTableError):
        ed_words_tables.read_tables(build_image(build_writes()), resources)


def test_press_strings_are_read():
    tables = data_tables.build_tables(build_image(build_writes()), build_resources())
    strings = tables["ui_strings"]
    assert strings["press_date_format"] == "press_date_format %d"
    assert strings["press_copyright"] == "\u00a9"
    assert [strings[f"press_weekday_{ii}"] for ii in (0, 6)] == ["press_weekday 0", "press_weekday 6"]
    assert strings["press_month_11"] == "press_month 11"
    press_keys = ["press_byline", "press_export_format", "press_copyright", "press_date_format"]
    press_keys += [f"press_weekday_{ii}" for ii in range(7)] + [f"press_month_{ii}" for ii in range(12)]
    assert all(strings[key] for key in press_keys)


def test_validation_reports_missing_sound():
    resources = build_resources()
    tables = data_tables.build_tables(build_image(build_writes()), resources)
    del resources["WAVX"]["SCOOPWHO:500"]

    with pytest.raises(DataTableError):
        data_tables.validate_against_resources(tables, resources)


def test_short_voice_bank_is_rejected():
    resources = build_resources()
    resources["SNDB"]["LEVEL1:1000"] = bank_blob([1000])

    with pytest.raises(DataTableError):
        scoop_tables.read_levels(build_image(build_writes()), resources)


def test_address_outside_data_section_is_rejected():
    with pytest.raises(DataTableError):
        table_readers.read_u32_table(build_image({}), IMAGE_BASE, 1)


def wide(text):
    return text.encode("utf-16-le") + b"\x00\x00"


def test_string_block_and_help_topic():
    block = b"".join(struct.pack("<H", len(text)) + text.encode("utf-16-le") for text in ["title", "}1one", "two"] + [""] * 13)
    strings = shell_resources.parse_string_block(block, 626)
    assert strings == {10000: "title", 10001: "}1one", 10002: "two"}
    assert shell_resources.help_topic(strings, 10000, "}") == ["title", "one", "two"]
    with pytest.raises(table_readers.DataTableError):
        shell_resources.help_topic(strings, 10010, "}")


def test_dialog_template():
    template = bytearray(struct.pack("<IIHhhhh", 0x40, 0, 2, 0, 0, 10, 10))
    template += wide("") + wide("") + wide("title") + struct.pack("<H", 8) + wide("font")
    for identifier, text in ((2, "Done"), (0xFFFF, "body")):
        template += bytes(-len(template) % 4)
        template += struct.pack("<IIhhhhH", 0, 0, 0, 0, 1, 1, identifier)
        template += struct.pack("<HH", 0xFFFF, 0x80) + wide(text) + struct.pack("<H", 0)
    assert shell_resources.parse_dialog(bytes(template)) == [(2, "Done"), (0xFFFF, "body")]


@pytest.mark.skipif(not os.path.exists(RR3_EXE), reason="retail files not present")
def test_retail_counts_and_structure():
    with contextlib.redirect_stdout(io.StringIO()):
        resources = extract.load(RR3_RETAIL_ROOT)["resources"]
    tables = data_tables.extract(RR3_EXE, resources)
    data_tables.validate_against_resources(tables, resources)

    phrase_counts = [[len(part["phrases"]) for part in level["parts"]] for level in tables["scoop_levels"]]
    assert phrase_counts == [[83, 33, 36, 26], [84, 73, 55, 38], [100, 88, 51, 39, 44], [135, 100, 71, 38, 47, 64]]
    assert [len(level) for level in tables["scoop_stories"]] == [11, 13, 11, 8]
    assert all(len(sound_ids) == 6 for sound_ids in tables["scoop_feedback_voices"].values())
    assert [len(level) for level in tables["clue_stories"]] == [18, 30, 26, 16]
    assert len(tables["clue_mysteries"]) == 20
    assert [len(level) for level in tables["peek_stories"]] == [15, 14, 17, 18]
    assert [len(level) for level in tables["ed_words_stories"]] == [15, 18, 17, 15]
    assert all(tables["clue_mysteries"][story["pictures"][0]].startswith(story["answer_name"].rstrip(".")) for level in tables["clue_stories"] for story in level)
    assert len(tables["ui_strings"]) == 54 + CLUE_STRING_COUNT + PEEK_STRING_COUNT + ED_WORDS_STRING_COUNT + shell_tables.string_key_count()
    assert all(tables["ui_strings"].values())
    assert len(tables["help_topics"]) == len(shell_resources.HELP_TOPIC_IDS) == 31
    assert all(len(pages) >= 2 and not any(page.startswith("}") for page in pages) for pages in tables["help_topics"].values())
