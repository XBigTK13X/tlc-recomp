import re

from pipeline.tlc.research import decomp_source

INDEXED_PATTERN = re.compile(r"\(&_?DAT_([0-9a-fA-F]{8})\)\[(\w+) \* (\d+)\]")
ROW_LIMIT = 64


def _read(image, address):
    try:
        return image.read_u32(address)
    except (ValueError, IndexError):
        return None


def _signed(value):
    if value is not None and value >= 0x80000000:
        return value - 0x100000000
    return value


def _row_count(image, function, variable):
    text = function.text()
    literal = re.search(rf"\b{variable}\s*<\s*(0x[0-9a-fA-F]+|\d+)\b", text)
    if literal:
        return decomp_source.number_value(literal.group(1)), None
    global_bound = re.search(rf"\b{variable}\s*<\s*_?DAT_([0-9a-fA-F]{{8}})", text)
    if global_bound:
        address = int(global_bound.group(1), 16)
        value = _read(image, address)
        if value is not None and 0 < value <= ROW_LIMIT:
            return value, None
        return None, f"row count read at runtime from DAT_{address:08x}"
    return None, "row count not found"


def expand(image, function, hotspot):
    cells = []
    variables = set()
    for text in hotspot["texts"]:
        match = INDEXED_PATTERN.fullmatch(text)
        if match:
            variables.add(match.group(2))
            cells.append(("indexed", int(match.group(1), 16), int(match.group(3))))
            continue
        constant = decomp_source.constant_argument(text)
        if constant is not None:
            cells.append(("constant", constant, 0))
            continue
        address = decomp_source.global_address(text)
        if address is not None:
            cells.append(("global", address, 0))
            continue
        cells.append(("unknown", text, 0))
    if not any(kind in ("indexed", "global") for kind, _value, _stride in cells):
        return None
    if len(variables) > 1:
        return {"rows": [], "note": "several index variables"}
    count = 1
    note = None
    if variables:
        count, note = _row_count(image, function, next(iter(variables)))
        if count is None:
            return {"rows": [], "note": note}
    rows = []
    for row in range(count):
        values = []
        for kind, value, stride in cells:
            if kind == "indexed":
                values.append(_signed(_read(image, value + row * stride * 4)))
            elif kind == "global":
                values.append(_signed(_read(image, value)))
            elif kind == "constant":
                values.append(value)
            else:
                values.append(None)
        rows.append(values)
    return {"rows": rows, "note": note if note else ("initial data section values" if not variables else None)}
