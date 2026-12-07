import json
import os
import re

DECOMPILED_SUFFIX = "_decompiled.c"
INDEX_SUFFIX = "_index.json"
HEADER_START = "/* ===="
HEADER_PATTERN = re.compile(r"^ \* Function: (\S+) @ ([0-9a-fA-F]{8})")
HEADER_END = " * ===="
NUMBER_PATTERN = re.compile(r"\b(0x[0-9a-fA-F]+|[0-9]+)\b")
IDENTIFIER_START = re.compile(r"[A-Za-z_0-9]")


class DecompFunction:
    def __init__(self, name, address):
        self.name = name
        self.address = address
        self.lines = []
        self.calls = []
        self.called_by = []
        self._indexed_body = None

    def label(self):
        return f"`{self.name}` @ {self.address:08x}"

    def code_lines(self):
        for line_number, text in self.lines:
            stripped = text.strip()
            if not stripped or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            yield line_number, text

    def text(self):
        return "\n".join(text for _line_number, text in self.lines)

    def indexed_body(self):
        if self._indexed_body is None:
            line_starts = []
            offset = 0
            for line_number, text in self.lines:
                line_starts.append((offset, line_number))
                offset += len(text) + 1
            self._indexed_body = (self.text(), line_starts)
        return self._indexed_body


class DecompSource:
    def __init__(self, decomp_dir, decomp_prefix):
        self.decomp_dir = decomp_dir
        self.functions = parse_functions(decompiled_path(decomp_dir, decomp_prefix))
        self.by_name = {function.name: function for function in self.functions}
        self.by_address = {function.address: function for function in self.functions}
        self._attach_call_graph(index_path(decomp_dir, decomp_prefix))

    def _attach_call_graph(self, index_path):
        with open(index_path, "r", encoding="utf-8") as file_handle:
            entries = json.load(file_handle)
        for entry in entries:
            function = self.by_name.get(entry["name"])
            if function is None:
                continue
            function.calls = [name for name in entry["calls"] if name in self.by_name]
            function.called_by = [name for name in entry["called_by"] if name in self.by_name]

    def function_at(self, address):
        return self.by_address.get(address)

    def name_at(self, address):
        function = self.by_address.get(address)
        if function is None:
            return f"code {address:08x}"
        return function.name

    def label_at(self, address):
        function = self.by_address.get(address)
        if function is None:
            return f"undecompiled code @ {address:08x}"
        return function.label()


def decompiled_path(decomp_dir, decomp_prefix):
    return os.path.join(decomp_dir, decomp_prefix + DECOMPILED_SUFFIX)


def index_path(decomp_dir, decomp_prefix):
    return os.path.join(decomp_dir, decomp_prefix + INDEX_SUFFIX)


def parse_functions(path):
    functions = []
    current = None
    in_header = False
    with open(path, "r", encoding="utf-8", errors="replace") as file_handle:
        for line_number, raw_line in enumerate(file_handle, start=1):
            line = raw_line.rstrip("\n")
            if line.startswith(HEADER_START):
                in_header = True
                current = None
                continue
            if in_header:
                match = HEADER_PATTERN.match(line)
                if match:
                    current = DecompFunction(match.group(1), int(match.group(2), 16))
                    functions.append(current)
                elif line.startswith(HEADER_END):
                    in_header = False
                continue
            if current is not None:
                current.lines.append((line_number, line))
    return functions


def number_value(token):
    if token.lower().startswith("0x"):
        return int(token, 16)
    return int(token)


def numbers_in(text):
    return [number_value(match.group(1)) for match in NUMBER_PATTERN.finditer(text)]


def split_arguments(text):
    arguments = []
    depth = 0
    current = []
    for character in text:
        if character in "([":
            depth += 1
        elif character in ")]":
            depth -= 1
        if character == "," and depth == 0:
            arguments.append("".join(current).strip())
            current = []
            continue
        current.append(character)
    tail = "".join(current).strip()
    if tail or arguments:
        arguments.append(tail)
    return arguments


def find_calls(function, callee_name):
    body, line_starts = function.indexed_body()
    needle = callee_name + "("
    calls = []
    search_from = 0
    while True:
        position = body.find(needle, search_from)
        if position < 0:
            break
        search_from = position + len(needle)
        if position > 0 and IDENTIFIER_START.match(body[position - 1]):
            continue
        end = _matching_parenthesis(body, position + len(needle) - 1)
        if end < 0:
            continue
        line_number = _line_for_offset(line_starts, position)
        if _is_definition(function, line_number):
            continue
        arguments = split_arguments(body[position + len(needle) : end])
        calls.append({"line": line_number, "arguments": arguments, "text": body[position : end + 1]})
    return calls


def parameter_names(function):
    signature = []
    for _line_number, text in function.lines:
        if text.strip() == "{":
            break
        signature.append(text)
    joined = " ".join(signature)
    start = joined.find("(")
    end = joined.rfind(")")
    if start < 0 or end < start:
        return set()
    names = set()
    for parameter in split_arguments(joined[start + 1 : end]):
        words = re.findall(r"\w+", parameter)
        if words:
            names.add(words[-1])
    return names


def _is_definition(function, line_number):
    return bool(function.lines) and line_number <= _signature_end(function)


def _signature_end(function):
    for line_number, text in function.lines:
        if text.strip() == "{":
            return line_number
    return 0


def _matching_parenthesis(text, open_index):
    depth = 0
    for index in range(open_index, len(text)):
        character = text[index]
        if character == "(":
            depth += 1
        elif character == ")":
            depth -= 1
            if depth == 0:
                return index
    return -1


def _line_for_offset(line_starts, offset):
    result = line_starts[0][1]
    for start, line_number in line_starts:
        if start > offset:
            break
        result = line_number
    return result


CAST_PATTERN = re.compile(r"^\((?:undefined\d?|short|ushort|int|uint|char|byte|code|undefined \*|short \*|int \*)\s*\**\)\s*")


def unwrap_argument(text):
    value = text.strip()
    while True:
        previous = value
        if value.startswith("CONCAT22(") and value.endswith(")"):
            inner = split_arguments(value[len("CONCAT22(") : -1])
            if len(inner) == 2:
                value = inner[1].strip()
        cast = CAST_PATTERN.match(value)
        if cast:
            value = value[cast.end() :].strip()
        if value.startswith("(") and value.endswith(")") and _matching_parenthesis(value, 0) == len(value) - 1:
            value = value[1:-1].strip()
        if value == previous:
            return value


def constant_argument(text):
    value = unwrap_argument(text)
    negative = value.startswith("-")
    digits = value[1:] if negative else value
    if not NUMBER_PATTERN.fullmatch(digits):
        return None
    number = number_value(digits)
    if negative:
        number = -number
    if number >= 0x80000000:
        number -= 0x100000000
    return number


def global_address(text):
    value = unwrap_argument(text)
    match = re.fullmatch(r"&?_?(?:PTR_)?(?:FUN_|LAB_|DAT_)?([0-9a-fA-F]{8})", value)
    if match is None:
        return None
    return int(match.group(1), 16)


def context_lines(function, line_number, radius):
    numbered = dict(function.lines)
    return [(number, numbered[number]) for number in range(line_number - radius, line_number + radius + 1) if number in numbered]
