from pipeline.games.rrf import (
    clip_tables,
    coin_counter_tables,
    entries,
    table_readers,
    week_days_tables,
    word_problems_tables,
)

ACTIVITY_TABLES = {
    "week_days": week_days_tables,
    "word_problems": word_problems_tables,
    "coin_counter": coin_counter_tables,
}
CUB = "cub"
PAPA_BEAR = "papa_bear"
RABBIT = "rabbit"
SPEAKERS = {0x00442658: CUB, 0x0044265C: PAPA_BEAR, 0x00442660: RABBIT}
QUEUES = {0x0044268C: False, 0x00442690: True}
MUSIC_VA = 0x00410F14
FIRST_VISIT_VAS = (
    0x004113C2,
    0x00411305,
    0x004113F4,
    0x00411413,
    0x00411432,
    0x00411451,
    0x00411470,
    0x0041148F,
    0x004114AE,
    0x004114CD,
    0x004114EC,
    0x0041150B,
    0x00411360,
    0x0041153D,
    0x0041155C,
)
BESIDE_COUNT = 2
WAY_IN_VA = 0x0041158D
ARRIVAL_VAS = (
    (0x00411642, 0x00411661),
    (0x00411685, 0x004116A4, 0x004116C3, 0x004116E2, 0x00411701),
    (0x00411725, 0x00411744),
)
ARRIVAL_DONE_VAS = (0x004115BE, 0x004115DD, 0x004115FC)
RETURN_VAS = ((0x004117F4,), (0x00411815,), (0x00411836,))
RETURN_DONE_VAS = (0x0041177A, 0x00411799, 0x004117B8)
FAREWELL_VAS = (0x00411961, 0x00411980)
ENTRY_VAS = {"word_problems": 0x004119B8, "coin_counter": 0x004119F0}
PAPA_BEAR_HINT_VAS = (0x00411A70, 0x00411A8F)
RABBIT_HINT_VAS = (0x00411AEA, 0x00411B09)
IDLE_VAS = (*PAPA_BEAR_HINT_VAS, 0x00411AB5)
CUB_HINTS = (0x00411A37, (0x00411A2D, *table_readers.PUSH_BYTE))
CUB_HINT_SPEAKER_VA = 0x00411A20
CUB_HINT_COUNT = 4
PICK_COUNTS = {
    0x00411619: len(ARRIVAL_VAS),
    0x004117D2: len(RETURN_VAS),
    0x00411A2D: CUB_HINT_COUNT,
}


def read_tables(image, resource_index):
    tables = {"store": read_store(image)}
    for name, module in ACTIVITY_TABLES.items():
        tables[name] = module.read_table(image, resource_index)
    return tables


def read_ui_strings(image, resource_index):
    return {}


def read_store(image):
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
        "hints": {
            CUB: read_cub_hints(image),
            PAPA_BEAR: [lines(PAPA_BEAR_HINT_VAS)],
            RABBIT: [lines(RABBIT_HINT_VAS)],
        },
        "idle": [[lines(IDLE_VAS)]],
        "farewell": lines(FAREWELL_VAS),
        "entries": {activity: lines((address,)) for activity, address in ENTRY_VAS.items()},
    }


def read_cub_hints(image):
    speaker = clip_tables.read_global(image, CUB_HINT_SPEAKER_VA, SPEAKERS, "speaker")
    return [[{"speaker": speaker, "clip": clip}] for clip in table_readers.read_voice_run(image, CUB_HINTS)]


def resource_keys_of(tables):
    store = tables["store"]
    return clip_tables.merge_kinds(
        {entries.SOUND: {store["music"]}},
        clip_tables.clip_kinds(line["clip"] for speech in clip_tables.inside_speeches(store) for line in speech),
        *(module.resource_keys_of(tables[name]) for name, module in ACTIVITY_TABLES.items()),
    )


def validate(tables, resource_index):
    clip_tables.validate_inside("store", tables["store"], BESIDE_COUNT)
    for name, module in ACTIVITY_TABLES.items():
        module.validate(tables[name], resource_index)
