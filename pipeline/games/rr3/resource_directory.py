import struct

from pipeline.tlc.pe_image import PeFormatError

DIRECTORY_NAME = "RESOURCE_DIRECTORY"
DIRECTORY_ID = 1
NAMED_FLAG = 0x80000000
OFFSET_MASK = 0x7FFFFFFF
SUBDIRECTORY_ENTRY_HEADER = 16


class ResourceDirectoryError(ValueError):
    pass


def _read_name(data, section_start, offset):
    length = struct.unpack_from("<H", data, section_start + offset)[0]
    start = section_start + offset + 2
    return data[start : start + 2 * length].decode("utf-16le")


def _entries(data, section_start, directory_offset):
    named, numbered = struct.unpack_from("<HH", data, section_start + directory_offset + 12)
    result = []
    for index in range(named + numbered):
        name_field, target = struct.unpack_from("<II", data, section_start + directory_offset + SUBDIRECTORY_ENTRY_HEADER + index * 8)
        key = _read_name(data, section_start, name_field & OFFSET_MASK).upper() if name_field & NAMED_FLAG else name_field
        result.append((key, target))
    return result


def _find(entries, wanted):
    for key, target in entries:
        if key == wanted:
            return target
    raise ResourceDirectoryError(f"no PE resource entry {wanted!r}")


def read_blob(data):
    if len(data) < 64 or data[:2] != b"MZ":
        raise PeFormatError("not an MZ executable")
    pe_offset = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe_offset : pe_offset + 4] != b"PE\x00\x00":
        raise PeFormatError("no PE header")
    section_count = struct.unpack_from("<H", data, pe_offset + 6)[0]
    optional_size = struct.unpack_from("<H", data, pe_offset + 20)[0]
    resource_rva = struct.unpack_from("<I", data, pe_offset + 24 + 96 + 16)[0]
    if resource_rva == 0:
        raise ResourceDirectoryError("executable has no resource table")
    section_start = None
    for index in range(section_count):
        entry = pe_offset + 24 + optional_size + index * 40
        virtual_address = struct.unpack_from("<I", data, entry + 12)[0]
        raw_pointer = struct.unpack_from("<I", data, entry + 20)[0]
        if virtual_address == resource_rva:
            section_start = raw_pointer
    if section_start is None:
        raise ResourceDirectoryError("resource table section not found")
    type_target = _find(_entries(data, section_start, 0), DIRECTORY_NAME)
    id_target = _find(_entries(data, section_start, type_target & OFFSET_MASK), DIRECTORY_ID)
    language_target = _entries(data, section_start, id_target & OFFSET_MASK)[0][1]
    data_rva, size = struct.unpack_from("<II", data, section_start + (language_target & OFFSET_MASK))
    start = section_start + data_rva - resource_rva
    return data[start : start + size]


def parse(text):
    if isinstance(text, bytes):
        text = text.decode("latin-1")
    entries = []
    for line_number, line in enumerate(text.replace("\x1a", "").splitlines(), start=1):
        fields = line.split()
        if not fields:
            continue
        if len(fields) != 3 or not fields[0].isdigit():
            raise ResourceDirectoryError(f"line {line_number}: malformed directory line {line!r}")
        entries.append((fields[1], int(fields[0]), fields[2].upper()))
    return entries


def to_mapping(entries):
    mapping = {}
    for type_name, resource_id, container_file in entries:
        mapping.setdefault((type_name, resource_id), []).append(container_file)
    return mapping


def read(executable_bytes):
    return parse(read_blob(executable_bytes))


def compare(entries, containers):
    listed = to_mapping(entries)
    duplicates = sorted(key for key, files in listed.items() if len(files) > 1)
    missing_from_container = []
    for (type_name, resource_id), files in sorted(listed.items()):
        for file_name in files:
            name = file_name.rsplit(".", 1)[0]
            container = containers.get(name)
            if container is None or (type_name, resource_id) not in container:
                missing_from_container.append((type_name, resource_id, file_name))
    unlisted = []
    for name, held in sorted(containers.items()):
        for type_name, resource_id in sorted(held):
            if (type_name, resource_id) not in listed:
                unlisted.append((name, type_name, resource_id))
    return {"duplicates": duplicates, "missing_from_container": missing_from_container, "unlisted": unlisted}
