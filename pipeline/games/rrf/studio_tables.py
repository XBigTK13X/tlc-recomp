from pipeline.games.rrf import (
    clip_tables,
    entries,
    feelings_tables,
    missing_notes_tables,
    picture_painting_tables,
    table_readers,
)
from pipeline.games.rrf.table_readers import DataTableError

ACTIVITY_TABLES = {
    "feelings": feelings_tables,
    "missing_notes": missing_notes_tables,
    "picture_painting": picture_painting_tables,
}
INSIDE_ACTIVITIES = ("missing_notes", "picture_painting")
PIERRE = "pierre"
RABBIT = "rabbit"
SPEAKERS = {0x00441AAC: PIERRE, 0x00441AB0: RABBIT}
QUEUES = {0x00441AD4: False, 0x00441AD8: True}
MUSIC_VA = 0x00402709
FIRST_VISIT_VAS = (
    0x00402AB0,
    0x00402ACF,
    0x00402AEE,
    0x00402B0D,
    0x00402B2C,
    0x00402A4E,
    0x00402B5E,
    0x00402B7D,
    0x00402B9C,
    0x00402BBB,
    0x00402BDA,
    0x00402BF9,
    0x00402C18,
)
BESIDE_COUNT = 1
WAY_IN_VA = 0x00402C49
ARRIVAL_VAS = ((0x00402CDF, 0x00402CFE), (0x00402D22, 0x00402D41), (0x00402D65, 0x00402D84))
ARRIVAL_DONE_VAS = (0x00402C7A, 0x00402C99)
RETURN_VAS = ((0x00402E15,), (0x00402E36,), (0x00402E57,))
RETURN_DONE_VAS = (0x00402DBA, 0x00402DD9)
FAREWELL_VAS = (0x00402F51, 0x00402F70)
PIERRE_IDLE = (0x00402FFC, (0x00402FF2, *table_readers.PUSH_BYTE))
PIERRE_IDLE_QUEUE_VA = 0x00403002
RABBIT_IDLE_VA = 0x0040301E
HINT_VAS = {PIERRE: 0x00403053, RABBIT: 0x00403088}
IDLE_CHOICE_COUNT = 2
PICK_COUNTS = {0x00402CB6: len(ARRIVAL_VAS), 0x00402DF3: len(RETURN_VAS), 0x00402FD3: IDLE_CHOICE_COUNT}


def read_tables(image, resource_index):
    tables = {"studio": read_studio(image)}
    for name, module in ACTIVITY_TABLES.items():
        tables[name] = module.read_table(image, resource_index)
    return tables


def read_ui_strings(image, resource_index):
    return {}


def read_studio(image):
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
        "idle": [read_pierre_idle(image), [lines((RABBIT_IDLE_VA,))]],
        "farewell": lines(FAREWELL_VAS),
        "entries": {activity: [] for activity in INSIDE_ACTIVITIES},
    }


def read_pierre_idle(image):
    if clip_tables.read_global(image, PIERRE_IDLE_QUEUE_VA, QUEUES, "queue"):
        raise DataTableError("Pierre's idle lines stand in the second queue")
    return [[line] for line in clip_tables.read_spoken_run(image, SPEAKERS, PIERRE_IDLE)]


def resource_keys_of(tables):
    studio = tables["studio"]
    return clip_tables.merge_kinds(
        {entries.SOUND: {studio["music"]}},
        clip_tables.clip_kinds(line["clip"] for speech in clip_tables.inside_speeches(studio) for line in speech),
        *(module.resource_keys_of(tables[name]) for name, module in ACTIVITY_TABLES.items()),
    )


def validate(tables, resource_index):
    studio = tables["studio"]
    clip_tables.validate_inside("studio", studio, BESIDE_COUNT)
    if studio["idle"][0][0] != studio["hints"][PIERRE][0]:
        raise DataTableError("Pierre's first idle line is not his hint")
    for name, module in ACTIVITY_TABLES.items():
        module.validate(tables[name], resource_index)
