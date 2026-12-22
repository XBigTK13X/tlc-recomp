import struct

from pipeline.games.rrk import animations, texts

DATA_SECTION = ".data"
CODE_SECTION = ".text"
SHARED_LIBRARY = "Common"
IMMEDIATE_FORMATS = {1: "<b", 4: "<i"}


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


def read_u32_table(image, virtual_address, count):
    return image.read_u32_array(require_section(image, virtual_address, DATA_SECTION), count)


def read_int_table(image, virtual_address, count, item_format):
    layout = struct.Struct(f"<{count}{item_format}")
    raw = image.read_bytes(require_section(image, virtual_address, DATA_SECTION), layout.size)
    return list(layout.unpack(raw))


def read_string(image, virtual_address):
    raw = image.read_c_string(require_section(image, virtual_address, DATA_SECTION))
    if not raw:
        raise DataTableError(f"string at 0x{virtual_address:08X} is empty")
    return raw.decode("cp1252")


def read_ui_string(image, virtual_address):
    text = read_string(image, virtual_address)
    texts.placeholders(text.encode("cp1252"))
    return text


def resource_key(loaded, library_name, define_name):
    kind, _, name = define_name.partition("_")
    for candidate in (library_name, SHARED_LIBRARY):
        for row_kind, row_name, resource_id, _ in loaded["libraries"][candidate]["names"]:
            if (row_kind, row_name.upper()) == (kind, name.upper()):
                return f"{candidate}:{resource_id}"
    raise DataTableError(f"{define_name} is in neither {library_name} nor {SHARED_LIBRARY}")


def named_key(image, loaded, library_name, virtual_address, *values):
    define_name = read_string(image, virtual_address)
    if values:
        try:
            define_name = define_name % values
        except TypeError as error:
            raise DataTableError(f"string at 0x{virtual_address:08X} does not take {len(values)} values") from error
    return resource_key(loaded, library_name, define_name)


def animation_descriptor(loaded, key):
    library_name, _, resource_id = key.partition(":")
    entry = loaded["libraries"][library_name]["resources"][("ANI", int(resource_id))]
    trailing = animations.TRAILING_DESCRIPTOR_BYTES.get((library_name, int(resource_id)), (0, ""))[0]
    return animations.parse_descriptor(entry["descriptor"], animations.KIND_ANIMATION, trailing=trailing)
