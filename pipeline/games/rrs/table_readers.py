import struct

from pipeline.games.rrs import texts
from pipeline.tlc import pe_resources

CODE_SECTION = "CODE"
DATA_SECTION = "DATA"
STARTUP_FILES = ("SAMSPCH", "SAMANIM", "BEZEL", "BEZSPCH")
IMMEDIATE_FORMATS = {1: "<b", 2: "<H", 4: "<i"}
PUSH_BYTE = (bytes.fromhex("6a"), 1)
PUSH_DWORD = (bytes.fromhex("68"), 4)
MOVE_SI = (bytes.fromhex("66be"), 2)
MOVE_DI = (bytes.fromhex("66bf"), 2)
MOVE_BX = (bytes.fromhex("66bb"), 2)
ADD_ESI = (bytes.fromhex("81c6"), 4)
ADD_EAX = (bytes.fromhex("05"), 4)
ADD_EDI = (bytes.fromhex("81c7"), 4)
ADD_DI = (bytes.fromhex("6681c7"), 2)
LEA_EAX_EDI = (bytes.fromhex("8d87"), 4)
SHIFT_ESI_RIGHT = (bytes.fromhex("c1fe"), 1)
COMPARE_AX = (bytes.fromhex("6683f8"), 1)
MOVE_CURRENT_CLIP = (bytes.fromhex("66c705e6fb4800"), 2)
WORD_LIST_LIMIT = 64
POINTER_LIST_LIMIT = 32
CHOICE_LIMIT = 16

DIALOG_TYPE = 5
DIALOG_FONT_STYLE = 0x40
DIALOG_HEADER_SIZE = 18
DIALOG_NAME_COUNT = 3
DIALOG_STATIC_ID = 0xFFFF
DIALOG_ORDINAL_MARK = 0xFFFF

KEY_FIELDS = {
    "sound": "WAVE",
    "music": "WAVE",
    "lips": "LIPS",
    "composition": "COMB",
    "picture": "ASEQ",
    "sequence": "ASEQ",
    "text": "TEXT",
    "movie": "movies",
}


class DataTableError(ValueError):
    pass


def require_section(image, virtual_address, section_name):
    if image.section_of(virtual_address) != section_name:
        raise DataTableError(f"address 0x{virtual_address:08X} is outside the {section_name} section")
    return virtual_address


def read_code_immediate(image, virtual_address, opcode, width):
    require_section(image, virtual_address, CODE_SECTION)
    found = image.read_bytes(virtual_address, len(opcode))
    if found != opcode:
        raise DataTableError(f"unexpected instruction at 0x{virtual_address:08X}: {found.hex(' ')}")
    operand = image.read_bytes(virtual_address + len(opcode), width)
    return struct.unpack(IMMEDIATE_FORMATS[width], operand)[0]


def read_numbers(image, rows):
    return {name: read_code_immediate(image, *row) for name, row in rows.items()}


def read_table(image, virtual_address, count, item_format="h"):
    layout = struct.Struct(f"<{count}{item_format}")
    raw = image.read_bytes(require_section(image, virtual_address, DATA_SECTION), layout.size)
    return list(layout.unpack(raw))


def read_rows(image, virtual_address, row_count, column_count, item_format="h"):
    values = read_table(image, virtual_address, row_count * column_count, item_format)
    return [values[start : start + column_count] for start in range(0, len(values), column_count)]


def read_until_zero(image, virtual_address, limit, item_format="h"):
    size = struct.calcsize(item_format)
    values = []
    for index in range(limit):
        value = read_table(image, virtual_address + index * size, 1, item_format)[0]
        if value == 0:
            return values
        values.append(value)
    raise DataTableError(f"list at 0x{virtual_address:08X} has no end within {limit} entries")


def read_word_list(image, virtual_address):
    words = read_until_zero(image, virtual_address, WORD_LIST_LIMIT)
    if not words:
        raise DataTableError(f"list at 0x{virtual_address:08X} is empty")
    return words


def read_pointers(image, virtual_address, count):
    return read_table(image, virtual_address, count, "I")


def read_pointer_list(image, virtual_address):
    pointers = read_until_zero(image, virtual_address, POINTER_LIST_LIMIT, "I")
    if not pointers:
        raise DataTableError(f"pointer list at 0x{virtual_address:08X} is empty")
    return pointers


def read_counted_pointers(image, virtual_address):
    return read_pointers(image, virtual_address + 4, _choice_count(image, virtual_address, "i"))


def read_counted_words(image, virtual_address):
    return read_table(image, virtual_address + 2, _choice_count(image, virtual_address, "h"))


def _choice_count(image, virtual_address, item_format):
    count = read_table(image, virtual_address, 1, item_format)[0]
    if not 0 < count <= CHOICE_LIMIT:
        raise DataTableError(f"list at 0x{virtual_address:08X} has a count of {count}")
    return count


def read_string(image, virtual_address):
    raw = image.read_c_string(require_section(image, virtual_address, DATA_SECTION))
    if not raw:
        raise DataTableError(f"string at 0x{virtual_address:08X} is empty")
    return raw.decode("cp1252")


def find_key(loaded, files, type_name, number):
    entries = loaded["resources"].get(type_name, {})
    for file_name in (*STARTUP_FILES, *files):
        key = f"{file_name}:{number}"
        if key in entries:
            return key
    return None


def resource_key(loaded, files, type_name, number):
    key = find_key(loaded, files, type_name, number)
    if key is None:
        raise DataTableError(f"{type_name} {number} is in none of the files open with {', '.join(files) or 'the startup files'}")
    return key


def sound_keys(loaded, files, numbers):
    return [resource_key(loaded, files, "WAVE", number) for number in numbers]


def speech_steps(loaded, files, words, cues, lip_sync=True):
    steps = []
    for word in words:
        if word > 0:
            step = {"sound": resource_key(loaded, files, "WAVE", word)}
            lips = find_key(loaded, files, "LIPS", word) if lip_sync else None
            if lips:
                step["lips"] = lips
            steps.append(step)
        elif word in cues:
            steps.append({"cue": cues[word]})
        elif word > -100:
            steps.append({"pause": -word})
        else:
            raise DataTableError(f"speech code {word} has no meaning")
    return steps


def require_numbered_sections(name, level, loaded):
    layout = texts.parse(loaded["resources"]["TEXT"][level["text"]])
    if layout["shape"] != "layout":
        raise DataTableError(f"{name} has a text without sections")
    numbers = [section["section"][0] for section in layout["sections"]]
    if numbers != list(range(1, level["left_count"] + level["right_count"] + 1)):
        raise DataTableError(f"{name} does not number its sections from 1 to the sum of its counts")
    for section in layout["sections"]:
        if [command["command"] for command in section["commands"]] != ["text"]:
            raise DataTableError(f"{name} has a section that is not one text block")
    return layout["sections"]


def movie_key(loaded, file_name):
    stem, _, suffix = file_name.lower().rpartition(".")
    if suffix != "smk" or stem not in loaded["movies"]:
        raise DataTableError(f"{file_name!r} is not one of the movies")
    return stem


def collect_keys(value, found=None):
    found = {} if found is None else found
    if isinstance(value, dict):
        for name, item in value.items():
            kind = KEY_FIELDS.get(name) or KEY_FIELDS.get(name.removesuffix("s"))
            if kind and isinstance(item, str):
                found.setdefault(kind, set()).add(item)
            elif kind and isinstance(item, list) and all(isinstance(key, str) for key in item):
                found.setdefault(kind, set()).update(item)
            else:
                collect_keys(item, found)
    elif isinstance(value, list):
        for item in value:
            collect_keys(item, found)
    return found


def read_dialogs(image):
    return {number: parse_dialog(data) for number, data in pe_resources.read(image).get(DIALOG_TYPE, {}).items()}


def _read_dialog_name(data, offset):
    if struct.unpack_from("<H", data, offset)[0] == DIALOG_ORDINAL_MARK:
        return "", offset + 4
    end = offset
    while struct.unpack_from("<H", data, end)[0]:
        end += 2
    return data[offset:end].decode("utf-16-le"), end + 2


def parse_dialog(data):
    style = struct.unpack_from("<I", data, 0)[0]
    item_count = struct.unpack_from("<H", data, 8)[0]
    offset = DIALOG_HEADER_SIZE
    names = []
    for _ in range(DIALOG_NAME_COUNT):
        name, offset = _read_dialog_name(data, offset)
        names.append(name)
    if style & DIALOG_FONT_STYLE:
        _, offset = _read_dialog_name(data, offset + 2)
    lines = []
    buttons = {}
    for _ in range(item_count):
        offset = (offset + 3) & ~3
        number = struct.unpack_from("<H", data, offset + 16)[0]
        _, offset = _read_dialog_name(data, offset + 18)
        text, offset = _read_dialog_name(data, offset)
        offset += 2 + struct.unpack_from("<H", data, offset)[0]
        if number == DIALOG_STATIC_ID:
            lines.append(text)
        else:
            buttons[number] = text.replace("&", "")
    return {"title": names[-1], "body": " ".join(lines).replace("\r", "\n"), "buttons": buttons}
