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
STORE_EAX = (bytes.fromhex("a3"), 4)
STORE_DISTANCE = 11
SPEAKER_DISTANCE = 8
RUN_SPEAKER_DISTANCE = 23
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


def read_spoken_run(image, speakers, run):
    speaker = read_global(image, run[0] - RUN_SPEAKER_DISTANCE, speakers, "speaker")
    return [{"speaker": speaker, "clip": clip} for clip in table_readers.read_voice_run(image, run)]


def read_queued_line(image, speakers, queues, address):
    line = read_line(image, speakers, address)
    if read_global(image, address + QUEUE_DISTANCE, queues, "queue"):
        line["beside"] = True
    return line


def read_queued_lines(image, speakers, queues, addresses):
    return [read_queued_line(image, speakers, queues, address) for address in addresses]


def read_loaded_key(image, load_address, play_address, reader=PUSH_GLOBAL):
    loaded = read_id(image, load_address + STORE_DISTANCE, STORE_EAX)
    played = read_id(image, play_address, reader)
    if loaded != played:
        raise DataTableError(f"0x{play_address:08X} plays 0x{played:08X}, loaded at 0x{loaded:08X}")
    return str(read_id(image, load_address))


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


def inside_speeches(table):
    return [
        table["first_visit"],
        *table["arrivals"],
        table["arrivals_done"],
        *table["returns"],
        table["returns_done"],
        *(variant for variants in table["hints"].values() for variant in variants),
        *(variant for choice in table["idle"] for variant in choice),
        table["farewell"],
        *table["entries"].values(),
    ]


def validate_inside(name, table, beside_count):
    if sum("beside" in line for line in table["first_visit"]) != beside_count:
        raise DataTableError(f"the first {name} visit needs {beside_count} lines beside the rest")
    way_in = table["first_visit"][0]["speaker"]
    for speech in (*table["arrivals"], table["arrivals_done"]):
        if speech[0]["speaker"] != way_in:
            raise DataTableError(f"a {name} arrival starts with {speech[0]['speaker']}")
