from pipeline.games.rrf import (
    clip_tables,
    entries,
    missing_words_tables,
    picture_spelling_tables,
    table_readers,
    word_blends_tables,
)
from pipeline.games.rrf.table_readers import DataTableError

ACTIVITY_TABLES = {
    "picture_spelling": picture_spelling_tables,
    "missing_words": missing_words_tables,
    "word_blends": word_blends_tables,
}
INSIDE_ACTIVITIES = ("missing_words", "word_blends")
OWL = "owl"
RABBIT = "rabbit"
SPEAKERS = {0x00442C88: OWL, 0x00442C8C: RABBIT}
QUEUES = {0x00442CB8: False, 0x00442CBC: True}
MUSIC_VA = 0x00417F3C
FIRST_VISIT_VAS = (
    0x0041830A,
    0x00418329,
    0x00418348,
    0x00418367,
    0x004182A8,
    0x00418399,
    0x004183B8,
    0x004183D7,
    0x004183F6,
    0x00418415,
    0x00418434,
)
WAY_IN_VA = 0x00418465
ARRIVAL_VAS = ((0x00418541, 0x00418560), (0x00418584, 0x004185A3), (0x004185C7, 0x004185E6))
ARRIVAL_DONE_VAS = (0x0041849E, 0x004184BD, 0x004184DC, 0x004184FB)
RETURN_VAS = ((0x00418696,), (0x004186B7,), (0x004186D8,))
RETURN_DONE_VAS = (0x0041861C, 0x0041863B, 0x0041865A)
FAREWELL_VAS = (0x004187D2, 0x004187F1)
IDLE_VAS = (((0x0041886E, 0x0041888D),), ((0x004188AE, 0x004188CD),))
HINT_VAS = {
    OWL: ((0x00418905, 0x00418924),),
    RABBIT: ((0x0041896F, 0x0041898E, 0x004189AD), (0x004189CE, 0x004189ED)),
}
PICK_COUNTS = {
    0x00418518: len(ARRIVAL_VAS),
    0x00418674: len(RETURN_VAS),
    0x00418854: len(IDLE_VAS),
    0x00418955: len(HINT_VAS[RABBIT]),
}


def read_tables(image, resource_index):
    tables = {"treehouse": read_treehouse(image)}
    for name, module in ACTIVITY_TABLES.items():
        tables[name] = module.read_table(image, resource_index)
    return tables


def read_ui_strings(image, resource_index):
    return {}


def read_treehouse(image):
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
        "hints": {speaker: [lines(variant) for variant in variants] for speaker, variants in HINT_VAS.items()},
        "idle": [[lines(variant) for variant in choice] for choice in IDLE_VAS],
        "farewell": lines(FAREWELL_VAS),
        "entries": {activity: [] for activity in INSIDE_ACTIVITIES},
    }


def treehouse_speeches(table):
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


def resource_keys_of(tables):
    treehouse = tables["treehouse"]
    return clip_tables.merge_kinds(
        {entries.SOUND: {treehouse["music"]}},
        clip_tables.clip_kinds(line["clip"] for speech in treehouse_speeches(treehouse) for line in speech),
        *(module.resource_keys_of(tables[name]) for name, module in ACTIVITY_TABLES.items()),
    )


def validate(tables, resource_index):
    treehouse = tables["treehouse"]
    if sum("beside" in line for line in treehouse["first_visit"]) != 1:
        raise DataTableError("the first treehouse visit needs one line beside the rest")
    way_in = treehouse["first_visit"][0]["speaker"]
    for speech in (*treehouse["arrivals"], treehouse["arrivals_done"]):
        if speech[0]["speaker"] != way_in:
            raise DataTableError(f"a treehouse arrival starts with {speech[0]['speaker']}")
    for name, module in ACTIVITY_TABLES.items():
        module.validate(tables[name], resource_index)
