import struct

SECTOR_SIZE = 512
MINI_SECTOR_SIZE = 64
MINI_CUTOFF = 4096
END_OF_CHAIN = 0xFFFFFFFE
FAT_SECTOR = 0xFFFFFFFD
FREE = 0xFFFFFFFF
NO_ENTRY = 0xFFFFFFFF
STORAGE = 1
STREAM = 2
ROOT = 5


def build(streams):
    entries = [{"name": "Root Entry", "kind": ROOT, "data": b"", "children": {}}]
    for path, data in streams.items():
        parent = entries[0]
        parts = path.split("/")
        for depth, part in enumerate(parts):
            if part not in parent["children"]:
                kind = STREAM if depth == len(parts) - 1 else STORAGE
                entry = {"name": part, "kind": kind, "data": data if kind == STREAM else b"", "children": {}}
                parent["children"][part] = len(entries)
                entries.append(entry)
            parent = entries[parent["children"][part]]
    sectors = []
    fat = []

    def add_chain(data):
        if not data:
            return END_OF_CHAIN
        first = len(sectors)
        count = (len(data) + SECTOR_SIZE - 1) // SECTOR_SIZE
        for ii in range(count):
            sectors.append(data[ii * SECTOR_SIZE : (ii + 1) * SECTOR_SIZE].ljust(SECTOR_SIZE, b"\x00"))
            fat.append(first + ii + 1 if ii + 1 < count else END_OF_CHAIN)
        return first

    mini_stream = bytearray()
    mini_fat = []
    for entry in entries[1:]:
        entry["start"] = END_OF_CHAIN
        if entry["kind"] != STREAM or not entry["data"]:
            continue
        if len(entry["data"]) >= MINI_CUTOFF:
            entry["start"] = add_chain(entry["data"])
            continue
        entry["start"] = len(mini_fat)
        count = (len(entry["data"]) + MINI_SECTOR_SIZE - 1) // MINI_SECTOR_SIZE
        for ii in range(count):
            mini_fat.append(len(mini_fat) + 1 if ii + 1 < count else END_OF_CHAIN)
        mini_stream += entry["data"].ljust(count * MINI_SECTOR_SIZE, b"\x00")
    entries[0]["start"] = add_chain(bytes(mini_stream))
    entries[0]["data"] = bytes(mini_stream)
    mini_fat_bytes = struct.pack(f"<{len(mini_fat)}I", *mini_fat)
    mini_fat_bytes += struct.pack("<I", FREE) * (-len(mini_fat) % (SECTOR_SIZE // 4))
    mini_fat_start = add_chain(mini_fat_bytes)
    directory_start = add_chain(_directory(entries))
    fat_count = 1
    while (len(sectors) + fat_count) > fat_count * (SECTOR_SIZE // 4):
        fat_count += 1
    fat_start = len(sectors)
    fat += [FAT_SECTOR] * fat_count
    fat += [FREE] * (fat_count * (SECTOR_SIZE // 4) - len(fat))
    fat_bytes = struct.pack(f"<{len(fat)}I", *fat)
    sectors += [fat_bytes[ii * SECTOR_SIZE : (ii + 1) * SECTOR_SIZE] for ii in range(fat_count)]
    header = bytearray(SECTOR_SIZE)
    header[0:8] = bytes.fromhex("d0cf11e0a1b11ae1")
    struct.pack_into("<HHHHH", header, 24, 0x3E, 3, 0xFFFE, 9, 6)
    struct.pack_into("<II", header, 44, fat_count, directory_start)
    mini_fat_count = len(mini_fat_bytes) // SECTOR_SIZE
    struct.pack_into("<IIIII", header, 56, MINI_CUTOFF, mini_fat_start, mini_fat_count, END_OF_CHAIN, 0)
    difat = list(range(fat_start, fat_start + fat_count))
    struct.pack_into("<109I", header, 76, *(difat + [FREE] * (109 - fat_count)))
    return bytes(header) + b"".join(sectors)


def _directory(entries):
    right = {}
    child = {}
    for index, entry in enumerate(entries):
        names = sorted(entry["children"], key=lambda name: (len(name), name.upper()))
        ordered = [entry["children"][name] for name in names]
        if ordered:
            child[index] = ordered[0]
        for current, following in zip(ordered, ordered[1:]):
            right[current] = following
    directory = bytearray()
    for index, entry in enumerate(entries):
        record = bytearray(128)
        encoded = entry["name"].encode("utf-16le")
        record[: len(encoded)] = encoded
        struct.pack_into("<HBB", record, 64, len(encoded) + 2, entry["kind"], 1)
        struct.pack_into("<III", record, 68, NO_ENTRY, right.get(index, NO_ENTRY), child.get(index, NO_ENTRY))
        size = len(entry["data"]) if entry["kind"] != STORAGE else 0
        struct.pack_into("<IQ", record, 116, entry.get("start", 0) if entry["kind"] != STORAGE else 0, size)
        directory += record
    empty = bytearray(128)
    struct.pack_into("<III", empty, 68, NO_ENTRY, NO_ENTRY, NO_ENTRY)
    while len(directory) % SECTOR_SIZE:
        directory += empty
    return bytes(directory)
