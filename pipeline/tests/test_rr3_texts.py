import os
import struct

import pytest

from pipeline.games.rr3 import texts
from pipeline.tlc import ne_container

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR3_GAME_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr3d", "RR3WIN32")


def padded(payload):
    return payload + bytes(-len(payload) % 512)


def record_blob(records, tag=b"T"):
    table_bytes = (len(records) + 1) * 2
    body = b""
    offsets = []
    for text in records:
        offsets.append(table_bytes + len(body))
        body += tag + b"\0" + text + b"\0"
    offsets.append(table_bytes + 2 + len(body))
    return padded(struct.pack(f"<{len(offsets)}H", *offsets) + b"\x01\x03" + body)


def phrase_blob(phrases):
    position = len(phrases) * 2
    offsets = []
    for phrase in phrases:
        offsets.append(position)
        position += len(phrase) + 1
    return padded(struct.pack(f"<{len(offsets)}H", *offsets) + b"".join(phrase + b"\0" for phrase in phrases))


@pytest.mark.parametrize(
    "text,tokens",
    [
        ("ab\rcd", [("text", "ab"), ("line_break",), ("text", "cd")]),
        ("ab\ncd", [("text", "ab"), ("line_break",), ("text", "cd")]),
        ("ab\r\ncd", [("text", "ab"), ("line_break",), ("text", "cd")]),
        ("\r\r", [("line_break",), ("line_break",)]),
        ("a\tb", [("text", "a"), ("tab",), ("text", "b")]),
        ("\xff\x02\xffa", [("underline_toggle",), ("text", "a")]),
        ("\xff\x03\x0e\xffa", [("color", 14), ("text", "a")]),
        ("\xff\x05\xffa", [("center_toggle",), ("text", "a")]),
        ("\xff\x06TdRnWySo\xff", [("sentence_order", "TdRnWySo")]),
        ("\xff\x06S=1,20,0,3\xff", [("suspects", (1, 20, 0, 3))]),
        ("a %s.", [("text", "a "), ("field",), ("text", ".")]),
        ("\x17\x18", [("text", "\x17\x18")]),
    ],
)
def test_tokens(text, tokens):
    assert texts.tokenize(text) == tokens


@pytest.mark.parametrize(
    "text",
    [
        "\xff\x01\xff",
        "\xff\x07\xff",
        "\xff\x04\x28\x28\xff",
        "\xff\x02x\xff",
        "\xff\x05x\xff",
        "\xff\x03\xff",
        "\xff\x03ab\xff",
        "\xff\x05",
        "\xff\x06TD",
        "\xff\x06\xff",
        "\xff\x06TQ\xff",
        "\xff\x06S=1,2,3\xff",
        "\xff\x06S=1,2,3,x\xff",
        "100%",
        "%d",
        "a\x01b",
        "a\x7fb",
        "a\x80b",
    ],
)
def test_bad_tokens_fail(text):
    with pytest.raises(texts.TextFormatError):
        texts.tokenize(text)


def test_record_shape():
    parsed = texts.parse_text(record_blob([b"ab %s", b"\xff\x05\xffcd"]))
    assert parsed == {
        "shape": "records",
        "records": [{"tag": "T", "text": "ab %s"}, {"tag": "T", "text": "\xff\x05\xffcd"}],
    }
    assert texts.parse_text(record_blob([b"ab"], tag=b"G"))["records"][0]["tag"] == "G"


@pytest.mark.parametrize("payload", [b"Title\r\rBody text.", b"\xff\x03\x0e\xffBody\r"])
def test_prose_shape(payload):
    assert texts.parse_text(padded(payload + b"\0")) == {"shape": "prose", "text": payload.decode("latin-1")}


def corrupted(blob, position, value):
    changed = bytearray(blob)
    changed[position] = value
    return bytes(changed)


@pytest.mark.parametrize(
    "blob",
    [
        record_blob([b"ab", b"cd"], tag=b"Q"),
        corrupted(record_blob([b"ab", b"cd"]), 2, 9),
        corrupted(record_blob([b"ab", b"cd"]), 4, 9),
        corrupted(record_blob([b"ab", b"cd"]), 500, 1),
        record_blob([b"ab", b"cd"]) + bytes(512),
        record_blob([b"a\x01b"]),
        padded(b"\0"),
        b"x" * 512,
        b"abc\0",
        padded(b"abc\0def"),
    ],
)
def test_bad_texts_fail(blob):
    with pytest.raises(texts.TextFormatError):
        texts.parse_text(blob)


def test_phrases():
    assert texts.parse_phrases(phrase_blob([b"ab", b"c d"])) == ["ab", "c d"]
    assert texts.parse_phrases(bytes(512)) == []


@pytest.mark.parametrize(
    "blob",
    [
        b"",
        bytes(1024),
        corrupted(bytes(512), 100, 1),
        struct.pack("<H", 3) + bytes(510),
        corrupted(phrase_blob([b"ab", b"cd"]), 2, 9),
        phrase_blob([b"ab", b""]),
        phrase_blob([b"ab"]) + bytes(512),
        corrupted(phrase_blob([b"ab"]), 500, 1),
        phrase_blob([b"a\x02"]),
    ],
)
def test_bad_phrases_fail(blob):
    with pytest.raises(texts.TextFormatError):
        texts.parse_phrases(blob)


def retail_blobs(type_name):
    if not os.path.isdir(RR3_GAME_ROOT):
        pytest.skip("RR3 retail files not present")
    blobs = {}
    for file_name in ("RR300.DLL", "RR301.DLL", "RR302.DLL"):
        parsed = ne_container.read(os.path.join(RR3_GAME_ROOT, file_name))
        blobs.update(parsed["types"].get(type_name, {}))
    return blobs


def test_retail_texts():
    parsed = {resource_id: texts.parse_text(blob) for resource_id, blob in retail_blobs("TTTT").items()}
    assert len(parsed) == 283
    record_counts = {}
    prose_count = 0
    for entry in parsed.values():
        if entry["shape"] == "prose":
            prose_count += 1
        else:
            count = len(entry["records"])
            record_counts[count] = record_counts.get(count, 0) + 1
    assert prose_count == 153
    assert record_counts == {2: 65, 3: 64, 13: 1}


def test_retail_annotations_and_colors():
    tokens = []
    for blob in retail_blobs("TTTT").values():
        parsed = texts.parse_text(blob)
        strings = [parsed["text"]] if parsed["shape"] == "prose" else [record["text"] for record in parsed["records"]]
        for text in strings:
            tokens.extend(texts.tokenize(text))
    assert {token[1] for token in tokens if token[0] == "color"} <= set(range(1, 15))
    suspects = [token[1] for token in tokens if token[0] == "suspects"]
    assert suspects and all(0 <= number < 20 for numbers in suspects for number in numbers)
    assert not [token for token in tokens if token[0] == "tab"]


def test_retail_phrases():
    lengths = {resource_id: len(texts.parse_phrases(blob)) for resource_id, blob in retail_blobs("FFFF").items()}
    assert sorted(lengths) == list(range(36, 60))
    assert sorted(resource_id for resource_id, length in lengths.items() if not length) == [40, 41, 46, 47, 53]
