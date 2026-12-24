from pipeline.games.rrf import clip_tables, entries, table_readers
from pipeline.games.rrf.table_readers import COMPARE_EAX, PUSH_BYTE, DataTableError

BABS = "babs"
RABBIT = "rabbit"
SINGER = "singer"
SPEAKERS = {0x00441E14: BABS, 0x00441E10: RABBIT, 0x00441E0C: SINGER}
HABITAT_COUNT = 5
SET_COUNT = 2 * HABITAT_COUNT
WAY_IN_VA = 0x00408204
FIRST_VISIT_VAS = (0x00408230, 0x0040824F, 0x0040826E, 0x0040828D, 0x004082AC)
GREETINGS = (0x004082DC, (0x004082D2, *PUSH_BYTE))
HINT_VAS = {BABS: 0x00408A59, RABBIT: 0x00408A84, SINGER: 0x00408AAF}
IDLE_VAS = (0x00408A0A, 0x00408A2B)
PICK_COUNTS = {0x004089F0: len(IDLE_VAS)}
FAREWELLS = (0x004089A9, (0x0040899F, *PUSH_BYTE))
WAY_OUT_VA = 0x004089C9
WRONG_SOUND_VA = 0x0040843D
RIGHT_SOUND_VA = 0x004083CC
WRONG = (0x0040846B, (0x00408461, *PUSH_BYTE))
RIGHT = (0x004083FA, (0x004083F0, *PUSH_BYTE))
SOLVED = (0x00408802, (0x004087F8, *PUSH_BYTE))
HABITAT_CLIPS = (0x00408498, *clip_tables.ADD_EDX)
SET_CLIPS_VA = 0x0040841F
CROOK_SOUND_VAS = (0x00407C18, 0x00407C28)
USUAL_MUSIC_VA = 0x00407C67
MUSIC_CHOICES = (0x00407C54, (0x00407C4A, *PUSH_BYTE))
USUAL_MUSIC_ODDS_VA = 0x00407C3A
USUAL_MUSIC_ODDS = 2
NUMBERS = {
    "habitat_count": (0x00408128, *PUSH_BYTE),
    "single_set_habitat": (0x00408132, *COMPARE_EAX),
    "solved_for_class_two": (0x00408119, bytes.fromhex("803d89ce4300"), 1),
}
CLIP_LISTS = ("wrong", "right", "solved", "habitat_clips", "set_clips")


def read_table(image, resource_index):
    def lines(addresses):
        return clip_tables.read_lines(image, SPEAKERS, addresses)

    def spoken_run(run):
        return clip_tables.read_spoken_run(image, SPEAKERS, run)

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    clip_tables.require_count(image, USUAL_MUSIC_ODDS_VA, USUAL_MUSIC_ODDS)
    way_out = lines((WAY_OUT_VA,))
    return {
        **table_readers.read_numbers(image, NUMBERS),
        "first_visit": lines((WAY_IN_VA, *FIRST_VISIT_VAS)),
        "greetings": [[*lines((WAY_IN_VA,)), line] for line in spoken_run(GREETINGS)],
        "first_visit_question": lines((HINT_VAS[BABS],)),
        "hints": {speaker: [lines((address,))] for speaker, address in HINT_VAS.items()},
        "idle": [lines((address,)) for address in IDLE_VAS],
        "farewell": [[line, *way_out] for line in spoken_run(FAREWELLS)],
        "wrong_sound": table_readers.read_key(image, WRONG_SOUND_VA),
        "right_sound": table_readers.read_key(image, RIGHT_SOUND_VA),
        "wrong": table_readers.read_voice_run(image, WRONG),
        "right": table_readers.read_voice_run(image, RIGHT),
        "solved": table_readers.read_voice_run(image, SOLVED),
        "habitat_clips": table_readers.key_run(clip_tables.read_id(image, HABITAT_CLIPS[0], HABITAT_CLIPS[1:]), HABITAT_COUNT),
        "set_clips": table_readers.read_key_run(image, SET_CLIPS_VA, SET_COUNT),
        "crook_sounds": [table_readers.read_key(image, address) for address in CROOK_SOUND_VAS],
        "music": {
            "usual": table_readers.read_key(image, USUAL_MUSIC_VA),
            "choices": table_readers.read_voice_run(image, MUSIC_CHOICES),
        },
    }


def speeches_of(table):
    return [
        table["first_visit"],
        *table["greetings"],
        table["first_visit_question"],
        *(variant for variants in table["hints"].values() for variant in variants),
        *table["idle"],
        *table["farewell"],
    ]


def resource_keys_of(table):
    clips = {line["clip"] for speech in speeches_of(table) for line in speech}
    clips.update(clip for name in CLIP_LISTS for clip in table[name])
    effects = {table["wrong_sound"], table["right_sound"], *table["crook_sounds"]}
    music = table["music"]
    return clip_tables.merge_kinds(
        {entries.SOUND: effects | {music["usual"], *music["choices"]}},
        clip_tables.clip_kinds(clips),
    )


def validate(table, resource_index):
    if table["habitat_count"] != HABITAT_COUNT:
        raise DataTableError(f"the animal map has {table['habitat_count']} habitats, expected {HABITAT_COUNT}")
    if table["single_set_habitat"] not in range(HABITAT_COUNT):
        raise DataTableError(f"habitat {table['single_set_habitat']} with one set does not exist")
    if table["music"]["usual"] not in table["music"]["choices"]:
        raise DataTableError("the usual music of the animal map is not one of its choices")
    clips = [clip for name in CLIP_LISTS for clip in table[name]]
    if len(set(clips)) != len(clips):
        raise DataTableError("the answers of the animal map share clips")
