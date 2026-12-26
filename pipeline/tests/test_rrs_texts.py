import collections
import struct

import pytest

from pipeline.games.rrs import fingerprint, resources, texts
from pipeline.tests.test_rrs_loader import rrs_loaded
from pipeline.tlc.pe_image import PeImage

RETAIL_KINDS = {"board": 1, "screen": 19, "lines": 4}
RETAIL_COMMANDS = {"text": 122, "hot_spot": 21, "typing_area": 3}
RETAIL_SECTIONS = 109
RETAIL_LINES = 182
RETAIL_BLANK_LINES = 6
RETAIL_MARKED_RUNS = 83
RANKS_KEY = "BEZEL:25000"
WORD_LIST_KEY = "JOURNAL:3299"
HOT_ANIMATION_FORMAT_VA = 0x0048329B
FACT_TABLES = {"SCIENCE": 0x004800AC, "MMIRROR": 0x00481C3C}
FACT_TABLE_ROWS = 12


def text_blob(*lines, tail=b""):
    body = "".join(line + "\r" for line in lines).encode("mac_roman") + b"\0" + tail
    return body.ljust(-(-len(body) // 512) * 512, b"\0")


def screen_blob(*lines):
    return text_blob("&1,0", *lines, "&")


def test_sections_and_text_block():
    layout = texts.parse(text_blob("&1,0", "&T,10,20,110,120,2,16,c", "one", "", "two ", "&2,0", "&T,1,2,3,4,0,9,l", "x", "&"))
    assert (layout["shape"], layout["kind"], layout["page_counts"]) == ("layout", "screen", None)
    assert [section["section"] for section in layout["sections"]] == [(1, 0), (2, 0)]
    block = layout["sections"][0]["commands"][0]
    assert block == {
        "command": "text",
        "rectangle": (10, 20, 110, 120),
        "skipped_lines": 2,
        "line_height": 16,
        "alignment": "center",
        "lines": [[{"text": "one", "marked": False}], [], [{"text": "two ", "marked": False}]],
    }
    assert layout["sections"][1]["commands"][0]["alignment"] == "left"


def test_find_section():
    layout = texts.parse(text_blob("&10,0", "&T,0,0,1,1,0,9,l", "a", "&1,0", "&T,0,0,1,1,0,9,l", "b", "&"))
    assert texts.find_section(layout, 0)["section"] == (10, 0)
    assert texts.find_section(layout, 1)["section"] == (1, 0)
    with pytest.raises(KeyError):
        texts.find_section(layout, 1, 1)


def test_blank_lines_before_the_first_text_line_are_skipped():
    layout = texts.parse(screen_blob("&T,0,0,9,9,0,9,l", "", "a", ""))
    assert layout["sections"][0]["commands"][0]["lines"] == [[{"text": "a", "marked": False}], []]


def test_underline_runs_carry_over_lines():
    layout = texts.parse(screen_blob("&T,0,0,9,9,0,9,l", "a~b", "c~ d"))
    assert layout["sections"][0]["commands"][0]["lines"] == [
        [{"text": "a", "marked": False}, {"text": "b", "marked": True}],
        [{"text": "c", "marked": True}, {"text": " d", "marked": False}],
    ]


def test_board_page_counts_runs_and_offsets():
    layout = texts.parse(text_blob("&0,1,0,0,0", "&1,0", "&T,100,50,200,150,1,16,l", "|a|b", "&"))
    section = layout["sections"][0]
    assert (layout["kind"], layout["page_counts"]) == ("board", (1, 0, 0, 0))
    assert [(run["text"], run["marked"]) for run in section["commands"][0]["lines"][0]] == [("", False), ("a", True), ("b", False)]
    assert texts.block_rectangle(layout, section["commands"][0]) == (172, 100, 268, 210)
    assert texts.text_bounds(layout, section) == (162, 116, 278, 210)


def test_hot_spots_snap_to_whole_lines_and_bounds_join_blocks():
    layout = texts.parse(
        screen_blob("&G,0,50,60,90,99", "&G,0,1,2,3,100", "&T,10,20,110,120,0,40,l", "a", "&T,5,30,60,150,0,40,l", "b")
    )
    section = layout["sections"][0]
    assert section["commands"][0] == {"command": "hot_spot", "unused": 0, "rectangle": (50, 60, 90, 99)}
    assert texts.text_bounds(layout, section) == (5, 20, 110, 150)
    assert texts.block_rectangle(layout, section["commands"][2]) == (10, 20, 110, 120)
    assert texts.hot_spot_rectangles(layout, section) == [(50, 60, 90, 100), (1, 2, 3, 140)]


def test_typing_area_keeps_its_opening_text():
    layout = texts.parse(screen_blob("&I,1,2,3,4,0,25,l", "a ", "&T,0,0,9,9,0,9,l", "b"))
    area = layout["sections"][0]["commands"][0]
    assert (area["command"], area["rectangle"], area["line_height"], area["lines"]) == ("typing_area", (1, 2, 3, 4), 25, ["a "])
    assert texts.hot_spot_rectangles(layout, layout["sections"][0]) == []


def test_plain_lines_and_encoding():
    assert texts.parse(text_blob("a", "", "b")) == {"shape": "lines", "lines": ["a", "", "b"]}
    assert texts.decode(b"\xa5\xd5".ljust(512, b"\0")) == "\u2022\u2019"


@pytest.mark.parametrize(
    "blob, message",
    [
        (b"a\r\0", "whole number"),
        (b"a" * 512, "no terminator"),
        (text_blob("a", tail=b"b"), "after the terminator"),
        (text_blob("a\tb"), "control bytes"),
        (bytes(512), "empty"),
        (b"a".ljust(512, b"\0"), "no line end"),
        (text_blob("&1,0", "&T,0,0,9,9,0,9,l", "a"), "bare &"),
        (text_blob("&T,0,0,9,9,0,9,l", "a", "&"), "before the first section"),
        (text_blob("&1,0", "a", "&"), "outside a text block"),
        (screen_blob("&X,1"), "not a known command"),
        (screen_blob("&T,0,0,9,9,0,9,r"), "not a known command"),
        (screen_blob("&G,0,1,2,3"), "not a known command"),
        (screen_blob("&T,0,0,9,9,0,0,l"), "line height"),
        (screen_blob("&T,0,0,9,9,0,9,l", "\u2022 a"), "retail skips"),
        (screen_blob("&T,0,0,9,9,0,9,l", "|a|"), "other kind"),
        (text_blob("&1,0", "&1,0", "&"), "listed twice"),
        (text_blob("&0,2,0,0,0", "&1,0", "&"), "page counts"),
    ],
)
def test_text_rejects(blob, message):
    with pytest.raises(texts.TextFormatError, match=message):
        texts.parse(blob)


def test_ranks_and_labels():
    rank_lines = [f"{number * 10} name {number}" for number in range(1, 7)]
    table = texts.ranks_and_labels([*rank_lines, ">first", ">second"])
    assert table["ranks"][0] == {"limit": 10, "name": "name 1"}
    assert table["labels"] == ["first", "second"]
    with pytest.raises(texts.TextFormatError, match="rank line"):
        texts.ranks_and_labels([">first"])
    with pytest.raises(texts.TextFormatError, match="label mark"):
        texts.ranks_and_labels([*rank_lines, "first"])


def test_word_list():
    assert texts.word_list(['"a b"', "cat", "dog", "*"]) == {"phrases": ["a b"], "entries": ['"a b"', "cat", "dog"]}
    with pytest.raises(texts.TextFormatError, match="no end line"):
        texts.word_list(["cat"])
    with pytest.raises(texts.TextFormatError, match="closing mark"):
        texts.word_list(['"a b', "*"])


def test_hot_animation_records():
    text = "x HOT_ANIM 1 2 3 4 c 700\rHOT_ANIM -5 6 7 8 d 9\r"
    assert texts.hot_animations(text) == [
        {"id": 700, "values": (1, 2, 3), "dropped": (4, "c")},
        {"id": 9, "values": (-5, 6, 7), "dropped": (8, "d")},
    ]
    assert texts.hot_animations("HOT_ANIM 1 2 3") == []


def test_retail_texts(rrs_loaded):
    parsed = {key: resources.parse("TEXT", blob) for key, blob in rrs_loaded["resources"]["TEXT"].items()}
    layouts = {key: text for key, text in parsed.items() if text["shape"] == "layout"}
    assert collections.Counter(text.get("kind", text["shape"]) for text in parsed.values()) == RETAIL_KINDS
    sections = [section for layout in layouts.values() for section in layout["sections"]]
    commands = [command for section in sections for command in section["commands"]]
    lines = [line for command in commands if command["command"] == "text" for line in command["lines"]]
    assert len(sections) == RETAIL_SECTIONS
    assert {section["section"][1] for section in sections} == {0}
    assert collections.Counter(command["command"] for command in commands) == RETAIL_COMMANDS
    assert len(lines) == RETAIL_LINES
    assert sum(not line for line in lines) == RETAIL_BLANK_LINES
    assert sum(run["marked"] for line in lines for run in line if run["text"]) == RETAIL_MARKED_RUNS
    for level in (1, 2, 3):
        layout = layouts[f"EMAIL:{3450 + level}"]
        assert len(texts.hot_spot_rectangles(layout, texts.find_section(layout, level))) == 6
        texts.find_section(layouts[f"JOURNAL:{3200 + level}"], level)
    assert not any(texts.hot_animations(texts.decode(blob)) for blob in rrs_loaded["resources"]["TEXT"].values())


def test_retail_text_tables(rrs_loaded):
    blobs = rrs_loaded["resources"]["TEXT"]
    table = texts.ranks_and_labels(texts.parse(blobs[RANKS_KEY])["lines"])
    assert (len(table["ranks"]), len(table["labels"])) == (6, 4)
    limits = [rank["limit"] for rank in table["ranks"]]
    assert limits == sorted(limits)
    words = texts.word_list(texts.parse(blobs[WORD_LIST_KEY])["lines"])
    assert (len(words["phrases"]), len(words["entries"])) == (2, 3113)


def test_fact_tables_name_texts(rrs_loaded):
    image = PeImage(rrs_loaded["file_bytes"][fingerprint.EXECUTABLE])
    blobs = rrs_loaded["resources"]["TEXT"]
    for container, address in FACT_TABLES.items():
        rows = struct.iter_unpack("<4i", image.read_bytes(address, 16 * FACT_TABLE_ROWS))
        for _, first_count, second_count, number in rows:
            layout = texts.parse(blobs[f"{container}:{number}"])
            assert len(layout["sections"]) == first_count + second_count
    assert image.read_c_string(HOT_ANIMATION_FORMAT_VA) == b"%d %d %d %d %c %d\r"
