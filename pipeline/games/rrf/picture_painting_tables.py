from pipeline.games.rrf import clip_tables, entries, table_readers
from pipeline.games.rrf.table_readers import ADD_EAX, COMPARE_EBX, PUSH_BYTE, DataTableError

SLOT_COUNT = 4
TOOL_COUNT = 4
COLOR_COUNT = 8
KEY_VAS = {
    "rest_track": 0x00404E40,
    "turn_to_player": 0x00406842,
    "turn_back": 0x0040693F,
    "glance": 0x00407449,
    "glance_back": 0x00407497,
    "first_visit_opening": 0x0040686E,
    "help_opening": 0x004074E3,
    "fill_sound": 0x00404E8C,
    "stamp_put_sound": 0x00404EAC,
    "stamp_take_sound": 0x00404EBC,
    "slot_sound": 0x00404F5F,
}
LIST_VAS = {
    "first_visit_closing": (0x00406892, 0x004068B1, 0x004068D0, 0x004068EF),
    "brush_sounds": (0x00404E9C, 0x00404E7C),
    "erase_sounds": (0x00404EE8, 0x00404EF8),
    "arrow_sounds": (0x00404F08, 0x00404F18),
}
TOUR_VAS = {"slots": 0x0040675B, "tools": 0x00406785, "colors": 0x004067AF}
TOUR_STAMP_VAS = (0x004067D9, 0x004067F4)
RUNS = {
    "greetings": (0x0040691F, (0x00406915, *PUSH_BYTE)),
    "hand_full": (0x00407556, (0x0040754C, *PUSH_BYTE)),
    "idle": (0x00407477, (0x0040746D, *PUSH_BYTE)),
    "remarks": (0x0040775D, (0x00407753, *PUSH_BYTE)),
    "farewells": (0x0040734D, (0x00407343, *PUSH_BYTE)),
}
SLOT_RUN_VAS = {"slot_names": 0x00405F27, "new_picture_farewells": 0x00407386}
PAINTING_GESTURES = (0x0040778C, *clip_tables.ADD_EDX)
PAINTING_GESTURE_COUNT = (0x00407784, bytes.fromhex("b9"), 4)
COLOR_SOUNDS = (0x00404ECE, *clip_tables.LOAD_EAX_FROM_EBX)
COUNTS = {(0x00404EE3, *COMPARE_EBX): COLOR_COUNT, (0x00404F5A, *COMPARE_EBX): TOOL_COUNT}
TOOL_SOUND_ROWS = {
    "tool_put_sounds": ((0x00404F2E, *ADD_EAX), bytes.fromhex("03c0")),
    "tool_take_sounds": ((0x00404F45, *clip_tables.ADD_EDX), bytes.fromhex("03d2")),
}
VOICES = ("first_visit_opening", "help_opening")
VOICE_LISTS = ("first_visit_closing", *RUNS, *SLOT_RUN_VAS)
GESTURES = ("rest_track", "turn_to_player", "turn_back", "glance", "glance_back")
EFFECTS = ("fill_sound", "stamp_put_sound", "stamp_take_sound", "slot_sound")
EFFECT_LISTS = ("brush_sounds", "erase_sounds", *TOOL_SOUND_ROWS, "color_sounds", "arrow_sounds")


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    for (address, *reader), count in COUNTS.items():
        clip_tables.require_count(image, address, count, reader)
    gesture_count = table_readers.read_code_immediate(image, *PAINTING_GESTURE_COUNT)
    return {
        **{name: key(address) for name, address in KEY_VAS.items()},
        **{name: [key(address) for address in addresses] for name, addresses in LIST_VAS.items()},
        "tour": {
            **{name: key(address) for name, address in TOUR_VAS.items()},
            "stamps": [key(address) for address in TOUR_STAMP_VAS],
        },
        **{name: table_readers.read_voice_run(image, run) for name, run in RUNS.items()},
        **{name: table_readers.read_key_run(image, address, SLOT_COUNT) for name, address in SLOT_RUN_VAS.items()},
        "painting_gestures": read_run(image, PAINTING_GESTURES, gesture_count),
        "color_sounds": read_run(image, COLOR_SOUNDS, COLOR_COUNT),
        **{name: read_tool_sounds(image, *rows) for name, rows in TOOL_SOUND_ROWS.items()},
    }


def read_run(image, row, count):
    return table_readers.key_run(table_readers.read_code_immediate(image, *row), count)


def read_tool_sounds(image, row, doubling_code):
    table_readers.require_code(image, row[0] - len(doubling_code), doubling_code)
    return read_run(image, row, 2 * TOOL_COUNT)[::2]


def voices_of(table):
    tour = table["tour"]
    clips = [table[name] for name in VOICES]
    clips += [clip for name in VOICE_LISTS for clip in table[name]]
    return [*clips, *(tour[name] for name in TOUR_VAS), *tour["stamps"]]


def gestures_of(table):
    return [*(table[name] for name in GESTURES), *table["painting_gestures"]]


def effects_of(table):
    return [*(table[name] for name in EFFECTS), *(sound for name in EFFECT_LISTS for sound in table[name])]


def resource_keys_of(table):
    return {
        entries.SOUND: set(effects_of(table)),
        entries.SPEECH: set(voices_of(table)),
        entries.TRACK: set(gestures_of(table)),
    }


def validate(table, resource_index):
    if table["idle"][-len(table["hand_full"]) :] != table["hand_full"]:
        raise DataTableError("the hand full lines of the painting are not its last idle lines")
    for name, keys, shared in (
        ("voices", voices_of(table), len(table["hand_full"])),
        ("gestures", gestures_of(table), 0),
        ("effects", effects_of(table), 0),
    ):
        if len(keys) - len(set(keys)) != shared:
            raise DataTableError(f"the {name} of the painting share ids")
