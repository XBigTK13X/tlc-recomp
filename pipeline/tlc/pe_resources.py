import struct

from pipeline.tlc.pe_image import PeFormatError

SECTION = ".rsrc"
DIRECTORY = struct.Struct("<IIHHHH")
DIRECTORY_ENTRY = struct.Struct("<II")
DATA_ENTRY = struct.Struct("<IIII")
HIGH_BIT = 0x80000000
LEVEL_COUNT = 3


def read(image):
    section = image.section(SECTION)
    start = section["raw_pointer"]
    blob = image.data[start : start + section["raw_size"]]
    resources = {}
    try:
        for type_id, type_offset in read_directory(blob, HIGH_BIT, 0):
            for resource_id, language_offset in read_directory(blob, type_offset, 1):
                languages = read_directory(blob, language_offset, 2)
                if len(languages) != 1:
                    raise PeFormatError(f"resource {type_id}/{resource_id} has {len(languages)} languages")
                relative_address, size = DATA_ENTRY.unpack_from(blob, languages[0][1])[:2]
                data = image.read_bytes(image.image_base + relative_address, size)
                resources.setdefault(type_id, {})[resource_id] = data
    except struct.error as error:
        raise PeFormatError("the resource directory runs past its section") from error
    return resources


def read_directory(blob, offset, level):
    if not offset & HIGH_BIT:
        raise PeFormatError(f"resource level {level} is not a directory")
    offset &= ~HIGH_BIT
    named_count, id_count = DIRECTORY.unpack_from(blob, offset)[4:]
    entries = []
    for entry_index in range(named_count + id_count):
        name, target = DIRECTORY_ENTRY.unpack_from(blob, offset + DIRECTORY.size + entry_index * DIRECTORY_ENTRY.size)
        if level == LEVEL_COUNT - 1 and target & HIGH_BIT:
            raise PeFormatError("resource directory is deeper than three levels")
        entries.append((read_name(blob, name), target))
    return entries


def read_name(blob, name):
    if not name & HIGH_BIT:
        return name
    offset = name & ~HIGH_BIT
    length = struct.unpack_from("<H", blob, offset)[0]
    return blob[offset + 2 : offset + 2 + length * 2].decode("utf-16-le")
