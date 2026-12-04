import struct

NAME_TABLE_TYPE = 15
DOS_HEADER_SIZE = 64
NE_HEADER_SIZE = 64
RESOURCE_ENTRY_SIZE = 12


class NeFormatError(ValueError):
    pass


def read(path):
    with open(path, "rb") as file_handle:
        data = file_handle.read()
    return parse(data, path)


def parse(data, source_name="<bytes>"):
    if len(data) < DOS_HEADER_SIZE or data[:2] != b"MZ":
        raise NeFormatError(f"{source_name}: not an MZ executable")
    ne_offset = struct.unpack_from("<I", data, 0x3C)[0]
    if ne_offset + NE_HEADER_SIZE > len(data) or data[ne_offset : ne_offset + 2] != b"NE":
        raise NeFormatError(f"{source_name}: no NE header at 0x{ne_offset:X}")
    resource_table_relative = struct.unpack_from("<H", data, ne_offset + 0x24)[0]
    raw_resources = _read_resource_table(data, ne_offset + resource_table_relative, source_name)
    name_map = {}
    if NAME_TABLE_TYPE in raw_resources:
        name_blobs = list(raw_resources[NAME_TABLE_TYPE].values())
        if len(name_blobs) != 1:
            raise NeFormatError(f"{source_name}: expected one name table, found {len(name_blobs)}")
        name_map = parse_name_table(name_blobs[0])
    types = {}
    unnamed = {}
    for type_id, entries in raw_resources.items():
        if type_id == NAME_TABLE_TYPE:
            continue
        for resource_id, blob in entries.items():
            type_name = name_map.get((type_id, resource_id))
            if type_name is None:
                unnamed.setdefault(type_id, {})[resource_id] = blob
            else:
                types.setdefault(type_name, {})[resource_id] = blob
    return {"types": types, "unnamed": unnamed}


def _read_resource_table(data, table_offset, source_name):
    align_shift = struct.unpack_from("<H", data, table_offset)[0]
    cursor = table_offset + 2
    resources = {}
    while True:
        type_id_raw = struct.unpack_from("<H", data, cursor)[0]
        if type_id_raw == 0:
            break
        count = struct.unpack_from("<H", data, cursor + 2)[0]
        cursor += 8
        type_id = type_id_raw & 0x7FFF
        entries = resources.setdefault(type_id, {})
        for _ in range(count):
            offset_units, length_units, _flags, resource_id_raw = struct.unpack_from("<HHHH", data, cursor)
            cursor += RESOURCE_ENTRY_SIZE
            offset = offset_units << align_shift
            length = length_units << align_shift
            if offset + length > len(data):
                raise NeFormatError(f"{source_name}: resource {type_id}:{resource_id_raw & 0x7FFF} outside file")
            resource_id = resource_id_raw & 0x7FFF
            if resource_id in entries:
                raise NeFormatError(f"{source_name}: duplicate resource {type_id}:{resource_id}")
            entries[resource_id] = data[offset : offset + length]
    return resources


def parse_name_table(blob):
    cursor = 0
    mapping = {}
    while cursor + 2 <= len(blob):
        record_length = struct.unpack_from("<H", blob, cursor)[0]
        if record_length == 0:
            break
        if cursor + record_length > len(blob) or record_length < 7:
            raise NeFormatError(f"name table record at {cursor} has bad length {record_length}")
        type_raw, id_raw = struct.unpack_from("<HH", blob, cursor + 2)
        name = blob[cursor + 6 : cursor + record_length].split(b"\x00", 1)[0].decode("ascii")
        mapping[(type_raw & 0x7FFF, id_raw & 0x7FFF)] = name
        cursor += record_length
    return mapping
