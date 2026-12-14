from pipeline.games.rr3 import texts

DATA_SECTION = "DATA"
SENTENCE_PART_KEYS = ("who_what", "did_what", "where", "when", "how", "why", "does_what", "do_what")


class DataTableError(ValueError):
    pass


def blob_of(resources, type_name, key):
    blobs = resources.get(type_name, {})
    if key not in blobs:
        raise DataTableError(f"{type_name} {key} missing from the retail resources")
    return blobs[key]


def require_data(image, virtual_address):
    if image.section_of(virtual_address) != DATA_SECTION:
        raise DataTableError(f"address 0x{virtual_address:08X} is outside the {DATA_SECTION} section")
    return virtual_address


def read_u32_table(image, virtual_address, count):
    return image.read_u32_array(require_data(image, virtual_address), count)


def read_ui_string(image, virtual_address):
    text = image.read_c_string(require_data(image, virtual_address)).decode("latin-1")
    if not text:
        raise DataTableError(f"string at 0x{virtual_address:08X} is empty")
    texts.tokenize(text)
    return text


def read_raw_string(image, virtual_address):
    text = image.read_c_string(require_data(image, virtual_address)).decode("latin-1")
    if not text:
        raise DataTableError(f"string at 0x{virtual_address:08X} is empty")
    return text


def read_pointed_strings(image, virtual_address, count):
    return [read_ui_string(image, pointer) for pointer in read_u32_table(image, virtual_address, count)]
