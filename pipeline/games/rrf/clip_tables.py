from pipeline.games.rrf import entries, table_readers
from pipeline.games.rrf.table_readers import PUSH_BYTE, PUSH_DWORD, DataTableError

PUSH_GLOBAL = (bytes.fromhex("ff35"), 4)
PUSH_INDEXED_EAX = (bytes.fromhex("ff3485"), 4)
PUSH_INDEXED_EDX = (bytes.fromhex("ff3495"), 4)
ADD_EBX = (bytes.fromhex("81c3"), 4)
ADD_ECX = (bytes.fromhex("81c1"), 4)
ADD_EDX = (bytes.fromhex("81c2"), 4)
ADD_ESI = (bytes.fromhex("81c6"), 4)
LOAD_EAX_FROM_EBX = (bytes.fromhex("8d83"), 4)
SPEAKER_DISTANCE = 8
QUEUE_DISTANCE = 5
FIRST_VOICE = 10000


def read_id(image, address, reader=PUSH_DWORD):
    return table_readers.read_code_immediate(image, address, *reader)


def read_global(image, address, names, label):
    variable = read_id(image, address, PUSH_GLOBAL)
    if variable not in names:
        raise DataTableError(f"unknown {label} 0x{variable:08X} at 0x{address:08X}")
    return names[variable]


def read_spoken(image, speakers, address, reader=PUSH_DWORD, distance=SPEAKER_DISTANCE, offset=0):
    clip_id = read_id(image, address, reader)
    return [read_global(image, address - distance, speakers, "speaker"), str(clip_id + offset)]


def read_line(image, speakers, address):
    speaker, clip = read_spoken(image, speakers, address)
    return {"speaker": speaker, "clip": clip}


def read_lines(image, speakers, addresses):
    return [read_line(image, speakers, address) for address in addresses]


def read_queued_line(image, speakers, queues, address):
    line = read_line(image, speakers, address)
    if read_global(image, address + QUEUE_DISTANCE, queues, "queue"):
        line["beside"] = True
    return line


def read_queued_lines(image, speakers, queues, addresses):
    return [read_queued_line(image, speakers, queues, address) for address in addresses]


def require_count(image, address, expected, reader=PUSH_BYTE):
    found = table_readers.read_code_immediate(image, address, *reader)
    if found != expected:
        raise DataTableError(f"0x{address:08X} picks from {found}, expected {expected}")


def clip_kinds(clips):
    kinds = {entries.TRACK: set(), entries.SPEECH: set()}
    for clip in clips:
        kinds[entries.SPEECH if int(clip) >= FIRST_VOICE else entries.TRACK].add(clip)
    return kinds


def merge_kinds(*groups):
    merged = {}
    for group in groups:
        for kind, keys in group.items():
            merged.setdefault(kind, set()).update(keys)
    return merged
