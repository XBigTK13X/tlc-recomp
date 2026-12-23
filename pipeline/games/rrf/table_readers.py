import struct

from pipeline.games.rrf import fingerprint

CODE_SECTION = "CODE"
DATA_SECTION = "DATA"
IMMEDIATE_FORMATS = {1: "<b", 4: "<i"}
PUSH_BYTE = (bytes.fromhex("6a"), 1)
PUSH_DWORD = (bytes.fromhex("68"), 4)
COMPARE_EAX = (bytes.fromhex("83f8"), 1)
COMPARE_EBX = (bytes.fromhex("83fb"), 1)
ADD_EAX = (bytes.fromhex("05"), 4)
MOVIE_PREFIX = "movies/"


class DataTableError(ValueError):
    pass


def require_section(image, virtual_address, section_name):
    if image.section_of(virtual_address) != section_name:
        raise DataTableError(f"address 0x{virtual_address:08X} is outside the {section_name} section")
    return virtual_address


def require_code(image, virtual_address, expected):
    found = image.read_bytes(require_section(image, virtual_address, CODE_SECTION), len(expected))
    if found != expected:
        raise DataTableError(f"unexpected instruction at 0x{virtual_address:08X}: {found.hex(' ')}")


def read_code_immediate(image, virtual_address, opcode, width):
    require_code(image, virtual_address, opcode)
    operand = image.read_bytes(virtual_address + len(opcode), width)
    return struct.unpack(IMMEDIATE_FORMATS[width], operand)[0]


def read_numbers(image, rows):
    return {name: read_code_immediate(image, *row) for name, row in rows.items()}


def read_int_table(image, virtual_address, count):
    layout = struct.Struct(f"<{count}i")
    raw = image.read_bytes(require_section(image, virtual_address, DATA_SECTION), layout.size)
    return list(layout.unpack(raw))


def read_indexed_table(image, row, count):
    return read_int_table(image, read_code_immediate(image, *row), count)


def read_shared_immediate(image, rows):
    values = {read_code_immediate(image, *row) for row in rows}
    if len(values) != 1:
        raise DataTableError(f"0x{rows[0][0]:08X} and its copies hold {sorted(values)}")
    return values.pop()


def read_string(image, virtual_address):
    raw = image.read_c_string(require_section(image, virtual_address, DATA_SECTION))
    if not raw:
        raise DataTableError(f"string at 0x{virtual_address:08X} is empty")
    return raw.decode("cp1252")


def read_key(image, virtual_address):
    return str(read_code_immediate(image, virtual_address, *PUSH_DWORD))


def read_key_run(image, virtual_address, count, first_offset=0):
    base = read_code_immediate(image, virtual_address, *ADD_EAX) + first_offset
    return key_run(base, count)


def read_voice_run(image, run):
    address, count = run
    return read_key_run(image, address, read_code_immediate(image, *count))


def read_handler(image, class_address, handler_address, index):
    require_section(image, class_address, CODE_SECTION)
    return image.read_u32(handler_address + 4 * image.read_u8(class_address + index))


def key_run(first_id, count):
    return [str(first_id + index) for index in range(count)]


def movie_key(retail_name):
    path = retail_name.replace(":", "/").replace("\\", "/").lower()
    if not path.startswith(MOVIE_PREFIX) or not path.endswith(".smk"):
        raise DataTableError(f"{retail_name!r} is not a movie path")
    return path.removesuffix(".smk")


def movie_file_key(file_name):
    root = fingerprint.MOVIE_DIRECTORY.rsplit("/", 1)[0] + "/"
    return movie_key(file_name.removeprefix(root))


def read_movie(image, virtual_address, *values):
    name = read_string(image, virtual_address)
    try:
        return movie_key(name % values)
    except TypeError as error:
        raise DataTableError(f"string at 0x{virtual_address:08X} does not take {len(values)} values") from error


def read_pushed_movie(image, virtual_address):
    return read_movie(image, read_code_immediate(image, virtual_address, *PUSH_DWORD))
