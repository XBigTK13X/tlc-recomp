import re

TEXT_ENCODING = "mac_roman"
BLOCK_SIZE = 512
LINE_END = "\r"
COMMAND_MARK = "&"
FIRST_SECTION_CHAPTER = 0
UNDERLINE_MARK = "~"
BLUE_MARK = "|"
MARKS = {"screen": UNDERLINE_MARK, "board": BLUE_MARK}

NUMBER = r"(-?\d+)"
SECTION_LINE = re.compile(rf"&{NUMBER},{NUMBER}")
PAGE_COUNTS_LINE = re.compile("&0" + f",{NUMBER}" * 4)
HOT_SPOT_LINE = re.compile("&G" + f",{NUMBER}" * 5)
BLOCK_LINE = re.compile("&([IT])" + f",{NUMBER}" * 6 + ",([lc])")
BLOCK_NAMES = {"T": "text", "I": "typing_area"}
ALIGNMENTS = {"l": "left", "c": "center"}

BOARD_BLOCK_OFFSETS = (72, 50, 68, 60)
BOARD_BOUNDS_OFFSETS = (62, 50, 78, 60)

RANK_COUNT = 6
RANK_LINE = re.compile(r"(\d+) (.+)")
LABEL_MARK = ">"
WORD_LIST_END = "*"
PHRASE_MARK = '"'

HOT_ANIMATION_RECORD = re.compile("HOT_ANIM." + rf"\s*{NUMBER}" * 4 + rf"\s*(\S)\s*{NUMBER}")


class TextFormatError(ValueError):
    pass


def decode(blob):
    if not blob or len(blob) % BLOCK_SIZE:
        raise TextFormatError(f"TEXT: {len(blob)} bytes is not a whole number of {BLOCK_SIZE}-byte blocks")
    end = blob.find(0)
    if end < 0:
        raise TextFormatError("TEXT: no terminator")
    if any(blob[end:]):
        raise TextFormatError(f"TEXT: nonzero bytes after the terminator at offset {end}")
    unexpected = sorted({byte for byte in blob[:end] if (byte < 0x20 and byte != 0x0D) or byte == 0x7F})
    if unexpected:
        raise TextFormatError(f"TEXT: control bytes {unexpected}")
    return blob[:end].decode(TEXT_ENCODING)


def parse(blob):
    text = decode(blob)
    if not text:
        raise TextFormatError("TEXT: empty")
    if not text.endswith(LINE_END):
        raise TextFormatError("TEXT: last line has no line end")
    lines = text[: -len(LINE_END)].split(LINE_END)
    if text.startswith(COMMAND_MARK):
        return _parse_layout(lines)
    return {"shape": "lines", "lines": lines}


def _numbers(groups):
    return tuple(int(group) for group in groups)


def _parse_layout(lines):
    page_counts = None
    match = PAGE_COUNTS_LINE.fullmatch(lines[0])
    if match:
        page_counts = _numbers(match.groups())
        lines = lines[1:]
    if not lines or lines[-1] != COMMAND_MARK:
        raise TextFormatError("TEXT: layout does not end with a bare & line")
    kind = "board" if page_counts else "screen"
    sections = []
    block = None
    for line_number, line in enumerate(lines[:-1], start=1):
        if not line.startswith(COMMAND_MARK):
            if block is None:
                raise TextFormatError(f"TEXT: line {line_number} is outside a text block")
            _add_line(block, line, line_number)
            continue
        match = SECTION_LINE.fullmatch(line)
        if match:
            block = None
            sections.append({"section": _numbers(match.groups()), "commands": []})
            continue
        if not sections:
            raise TextFormatError(f"TEXT: line {line_number} is a command before the first section")
        command = _parse_command(line, line_number)
        block = command if "lines" in command else None
        sections[-1]["commands"].append(command)
    keys = [section["section"] for section in sections]
    if len(set(keys)) != len(keys):
        raise TextFormatError("TEXT: a section is listed twice")
    if page_counts and sum(page_counts) != len(sections):
        raise TextFormatError(f"TEXT: page counts {page_counts} do not cover {len(sections)} sections")
    for section in sections:
        _split_runs(section, kind)
    return {"shape": "layout", "kind": kind, "page_counts": page_counts, "sections": sections}


def _parse_command(line, line_number):
    match = HOT_SPOT_LINE.fullmatch(line)
    if match:
        unused, *rectangle = _numbers(match.groups())
        return {"command": "hot_spot", "unused": unused, "rectangle": tuple(rectangle)}
    match = BLOCK_LINE.fullmatch(line)
    if match:
        letter, *numbers, alignment = match.groups()
        left, top, right, bottom, skipped_lines, line_height = _numbers(numbers)
        if line_height <= 0:
            raise TextFormatError(f"TEXT: line {line_number} has line height {line_height}")
        return {
            "command": BLOCK_NAMES[letter],
            "rectangle": (left, top, right, bottom),
            "skipped_lines": skipped_lines,
            "line_height": line_height,
            "alignment": ALIGNMENTS[alignment],
            "lines": [],
        }
    raise TextFormatError(f"TEXT: line {line_number} is not a known command")


def _add_line(block, line, line_number):
    if not block["lines"]:
        if not line:
            return
        if not line[0].isascii():
            raise TextFormatError(f"TEXT: line {line_number} opens a block with a character that retail skips")
    block["lines"].append(line)


def _split_runs(section, kind):
    mark = MARKS[kind]
    other_marks = [value for value in MARKS.values() if value != mark]
    marked = False
    for command in section["commands"]:
        if command["command"] != "text":
            continue
        split_lines = []
        for line in command["lines"]:
            if any(value in line for value in other_marks):
                raise TextFormatError(f"TEXT: a {kind} text holds the mark of the other kind")
            runs = []
            pieces = line.split(mark) if line else []
            for index, piece in enumerate(pieces):
                if index:
                    marked = not marked
                runs.append({"text": piece, "marked": marked})
            split_lines.append(runs)
        command["lines"] = split_lines


def find_section(layout, chapter, page=0):
    if chapter == FIRST_SECTION_CHAPTER:
        return layout["sections"][0]
    for section in layout["sections"]:
        if section["section"] == (chapter, page):
            return section
    raise KeyError((chapter, page))


def _offset(rectangle, offsets):
    return tuple(value + offset for value, offset in zip(rectangle, offsets, strict=True))


def block_rectangle(layout, command):
    if layout["kind"] == "board":
        return _offset(command["rectangle"], BOARD_BLOCK_OFFSETS)
    return command["rectangle"]


def text_bounds(layout, section):
    rectangles = []
    for command in section["commands"]:
        if command["command"] != "text":
            continue
        rectangle = command["rectangle"]
        if layout["kind"] == "board":
            left, top, right, bottom = _offset(rectangle, BOARD_BOUNDS_OFFSETS)
            rectangle = (left, top + command["skipped_lines"] * command["line_height"], right, bottom)
        rectangles.append(rectangle)
    lefts, tops, rights, bottoms = zip(*rectangles, strict=True)
    return (min(lefts), min(tops), max(rights), max(bottoms))


def hot_spot_rectangles(layout, section):
    commands = section["commands"]
    spots = [command["rectangle"] for command in commands if command["command"] == "hot_spot"]
    if not spots:
        return []
    text_top = text_bounds(layout, section)[1]
    line_height = [command["line_height"] for command in commands if "line_height" in command][-1]
    snapped = []
    for left, top, right, bottom in spots:
        if bottom < text_top:
            raise TextFormatError("TEXT: a hot spot ends above the text")
        line_count = (bottom - text_top) // line_height + 1
        snapped.append((left, top, right, text_top + line_count * line_height))
    return snapped


def ranks_and_labels(lines):
    ranks = []
    for line in lines[:RANK_COUNT]:
        match = RANK_LINE.fullmatch(line)
        if not match:
            raise TextFormatError("TEXT: a rank line is not a number and a name")
        ranks.append({"limit": int(match[1]), "name": match[2]})
    if len(ranks) != RANK_COUNT:
        raise TextFormatError(f"TEXT: {len(ranks)} ranks")
    labels = lines[RANK_COUNT:]
    if not all(line.startswith(LABEL_MARK) and line.count(LABEL_MARK) == 1 for line in labels):
        raise TextFormatError("TEXT: a label line does not hold exactly one label mark at its start")
    return {"ranks": ranks, "labels": [line[len(LABEL_MARK) :] for line in labels]}


def word_list(lines):
    if WORD_LIST_END not in lines:
        raise TextFormatError("TEXT: the word list has no end line")
    end = lines.index(WORD_LIST_END)
    if any(lines[end + 1 :]):
        raise TextFormatError("TEXT: lines after the end of the word list")
    entries = lines[:end]
    phrases = []
    for entry in entries:
        if not entry.startswith(PHRASE_MARK):
            break
        phrase = entry[1:].partition(PHRASE_MARK)
        if not phrase[1]:
            raise TextFormatError("TEXT: a phrase has no closing mark")
        phrases.append(phrase[0])
    return {"phrases": phrases, "entries": entries}


def hot_animations(text):
    records = []
    for match in HOT_ANIMATION_RECORD.finditer(text):
        first, second, third, fourth, letter, number = match.groups()
        records.append(
            {
                "id": int(number),
                "values": (int(first), int(second), int(third)),
                "dropped": (int(fourth), letter),
            }
        )
    return records
