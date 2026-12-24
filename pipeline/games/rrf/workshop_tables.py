from pipeline.games.rrf import (
    animal_map_tables,
    animal_riddles_tables,
    board_measure_tables,
    clip_tables,
    entries,
    table_readers,
)

ACTIVITY_TABLES = {
    "animal_map": animal_map_tables,
    "animal_riddles": animal_riddles_tables,
    "board_measure": board_measure_tables,
}
BABS = "babs"
RABBIT = "rabbit"
SPEAKERS = {0x00441E64: BABS, 0x00441E68: RABBIT}
QUEUES = {0x00441E94: False}
MUSIC_VA = 0x004090FB
FIRST_VISIT_VAS = (
    0x00409452,
    0x00409471,
    0x00409490,
    0x004094AF,
    0x004094CE,
    0x004094ED,
    0x0040950C,
    0x0040952B,
    0x0040954A,
    0x00409569,
    0x00409588,
    0x004095A7,
)
WAY_IN_VA = 0x004095D8
ARRIVAL_VAS = ((0x004096B4, 0x004096D3), (0x004096F7, 0x00409716), (0x0040973A, 0x00409759))
ARRIVAL_DONE_VAS = (0x00409611, 0x00409630, 0x0040964F, 0x0040966E)
RETURN_VAS = ((0x004097F4, 0x00409813), (0x00409834, 0x00409853), (0x00409874, 0x00409893))
RETURN_DONE_VAS = (0x0040978F, 0x004097AE)
FAREWELL_VAS = (0x0040998D, 0x004099AC)
ENTRY_VAS = {"animal_riddles": 0x004099E4, "board_measure": 0x00409A1C}
IDLE_VAS = (0x00409A67, 0x00409A88)
HINT_VAS = {BABS: 0x00409ABD, RABBIT: 0x00409AF2}
PICK_COUNTS = {0x0040968B: len(ARRIVAL_VAS), 0x004097CB: len(RETURN_VAS), 0x00409A4D: len(IDLE_VAS)}


def read_tables(image, resource_index):
    tables = {"workshop": read_workshop(image)}
    for name, module in ACTIVITY_TABLES.items():
        tables[name] = module.read_table(image, resource_index)
    return tables


def read_ui_strings(image, resource_index):
    return {}


def read_workshop(image):
    def lines(addresses):
        return clip_tables.read_queued_lines(image, SPEAKERS, QUEUES, addresses)

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    return {
        "music": table_readers.read_key(image, MUSIC_VA),
        "first_visit": lines(FIRST_VISIT_VAS),
        "arrivals": [lines((WAY_IN_VA, *variant)) for variant in ARRIVAL_VAS],
        "arrivals_done": lines((WAY_IN_VA, *ARRIVAL_DONE_VAS)),
        "returns": [lines(variant) for variant in RETURN_VAS],
        "returns_done": lines(RETURN_DONE_VAS),
        "hints": {speaker: [lines((address,))] for speaker, address in HINT_VAS.items()},
        "idle": [[lines((address,))] for address in IDLE_VAS],
        "farewell": lines(FAREWELL_VAS),
        "entries": {activity: lines((address,)) for activity, address in ENTRY_VAS.items()},
    }


def resource_keys_of(tables):
    workshop = tables["workshop"]
    return clip_tables.merge_kinds(
        {entries.SOUND: {workshop["music"]}},
        clip_tables.clip_kinds(line["clip"] for speech in clip_tables.inside_speeches(workshop) for line in speech),
        *(module.resource_keys_of(tables[name]) for name, module in ACTIVITY_TABLES.items()),
    )


def validate(tables, resource_index):
    clip_tables.validate_inside("workshop", tables["workshop"], 0)
    for name, module in ACTIVITY_TABLES.items():
        module.validate(tables[name], resource_index)
