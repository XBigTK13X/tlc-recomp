import os
import struct

MAGIC = b"DF\0\0"
FILE_HEADER = struct.Struct("<4sII")
ENTRY_HEADER = struct.Struct("<4sIII")
STORED = 0
COMPRESSED = 1


class ContainerError(ValueError):
    pass


def tag_name(tag_bytes):
    return tag_bytes.rstrip(b"\0").decode("latin-1")


def read_offsets(data, name):
    if len(data) < FILE_HEADER.size:
        raise ContainerError(f"{name}: {len(data)} bytes cannot hold a container header")
    magic, first_id, slot_count = FILE_HEADER.unpack_from(data)
    if magic != MAGIC:
        raise ContainerError(f"{name}: bad magic {magic!r}")
    data_start = FILE_HEADER.size + 4 * slot_count
    if slot_count == 0 or data_start > len(data):
        raise ContainerError(f"{name}: {slot_count} slots do not fit {len(data)} bytes")
    offsets = struct.unpack_from(f"<{slot_count}I", data, FILE_HEADER.size)
    return first_id, [data_start + offset for offset in offsets]


def read_entry(data, start, end, label):
    if end > len(data):
        raise ContainerError(f"{label}: ends at {end}, past the end of the file at {len(data)}")
    if end - start < ENTRY_HEADER.size:
        raise ContainerError(f"{label}: {end - start} bytes cannot hold an entry header")
    tag_bytes, flag, header_size, declared_size = ENTRY_HEADER.unpack_from(data, start)
    if header_size != ENTRY_HEADER.size:
        raise ContainerError(f"{label}: header size {header_size}, expected {ENTRY_HEADER.size}")
    if flag not in (STORED, COMPRESSED):
        raise ContainerError(f"{label}: unknown flag {flag}")
    payload = data[start + ENTRY_HEADER.size : end]
    if flag == STORED and declared_size != len(payload):
        raise ContainerError(f"{label}: declares {declared_size} bytes but stores {len(payload)}")
    return {"flag": flag, "kind": tag_name(tag_bytes), "declared_size": declared_size, "payload": payload}


def parse(data, name):
    first_id, offsets = read_offsets(data, name)
    entries = {}
    for index, (start, end) in enumerate(zip(offsets, offsets[1:])):
        resource_id = first_id + index
        if end < start:
            raise ContainerError(f"{name}:{resource_id}: ends at {end}, before its start at {start}")
        if end > start:
            entries[resource_id] = read_entry(data, start, end, f"{name}:{resource_id}")
    if offsets[-1] != len(data):
        raise ContainerError(f"{name}: last slot points to {offsets[-1]}, file ends at {len(data)}")
    return entries


def container_name(file_name):
    return os.path.splitext(os.path.basename(file_name))[0].upper().rsplit("_", 1)[-1]
