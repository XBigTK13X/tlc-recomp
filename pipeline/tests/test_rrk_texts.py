import collections
import os

import pytest

from pipeline.games.rrk import extract, texts
from pipeline.games.rrk.texts import TextFormatError

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRK_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrk")
STRING_COUNT = 188
LIBRARY_COUNTS = {"Path5E": 157, "Progress": 30, "SpikeArcade": 1}
PLACEHOLDER_COUNTS = {0: 158, 1: 1, 2: 29}


def test_plain_text_decodes_to_itself():
    entry = texts.parse(b"hello world.")
    assert entry["text"] == "hello world."
    assert entry["placeholders"] == []
    assert entry["length"] == 12


def test_loader_appends_one_terminator_and_reads_whole_stream():
    assert texts.terminated_buffer(b"abc") == b"abc\x00"
    assert texts.c_string(b"abc") == b"abc"
    assert texts.c_string(b"ab\x00cd") == b"ab"


def test_embedded_nul_is_rejected():
    with pytest.raises(TextFormatError):
        texts.parse(b"ab\x00cd")


def test_empty_stream_is_rejected():
    with pytest.raises(TextFormatError):
        texts.parse(b"")


@pytest.mark.parametrize("value", [0x01, 0x07, 0x1B, 0x7F])
def test_control_bytes_are_rejected(value):
    with pytest.raises(TextFormatError):
        texts.parse(b"a" + bytes([value]) + b"b")


@pytest.mark.parametrize("value", [0x09, 0x0A, 0x0D])
def test_whitespace_controls_are_kept(value):
    assert texts.parse(b"a" + bytes([value]) + b"b")["text"] == "a" + chr(value) + "b"


def test_high_bytes_decode_as_windows_ansi():
    assert texts.parse(b"caf\xe9")["text"] == "caf\u00e9"


def test_string_placeholders_are_counted_in_order():
    entry = texts.parse(b"%s went to %s.")
    assert entry["placeholders"] == ["s", "s"]
    assert texts.format_text(entry, ["Babs", "a farm"]) == "Babs went to a farm."


def test_number_placeholder_and_escaped_percent():
    entry = texts.parse(b"%d%% of %s")
    assert entry["placeholders"] == ["d", "s"]
    assert texts.format_text(entry, [50, "it"]) == "50% of it"


def test_unknown_placeholder_is_rejected():
    with pytest.raises(TextFormatError):
        texts.parse(b"value %q")
    with pytest.raises(TextFormatError):
        texts.parse(b"cut off %")


def test_wrong_value_count_is_rejected():
    entry = texts.parse(b"%s")
    with pytest.raises(TextFormatError):
        texts.format_text(entry, [])


def test_descriptor_on_a_string_is_rejected():
    loaded = {"libraries": {"Lib": {"resources": {("STR", 1): {"storage": "x", "payload": b"a", "descriptor": b"d"}}}}}
    with pytest.raises(TextFormatError):
        texts.decode_all(loaded)


def test_retail_counts():
    if not os.path.isdir(RRK_RETAIL_ROOT):
        pytest.skip("RRK retail files are not present")
    decoded = texts.decode_all(extract.load(RRK_RETAIL_ROOT))
    assert len(decoded) == STRING_COUNT
    assert dict(collections.Counter(key.split(":")[0] for key in decoded)) == LIBRARY_COUNTS
    assert dict(collections.Counter(len(entry["placeholders"]) for entry in decoded.values())) == PLACEHOLDER_COUNTS
    assert all(entry["length"] > 0 for entry in decoded.values())
