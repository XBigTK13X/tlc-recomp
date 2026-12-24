import itertools
import struct

from pipeline.games.rrf import clip_tables, entries, table_readers, texts
from pipeline.games.rrf.table_readers import COMPARE_EAX, COMPARE_EBX, PUSH_BYTE, DataTableError

TUNE_COUNT = 10
PHRASE_COUNT = 4
NOTE_COUNT = 8
LAST_TUNE_VA = 0x004042C0
TUNE_CASES = (0x004042C9, bytes.fromhex("ff2485"), 4)
LOAD_TITLE = (bytes.fromhex("be"), 4)
LOAD_SONG = (bytes.fromhex("bf"), 4)
SONG_DISTANCE = 5
FIRST_VISIT_VAS = (0x004044EC, 0x0040450B)
HELP_VAS = (0x0040445F, 0x00404480, 0x004044A1)
HELD_BACK_OPENING = (0x004041FC, *COMPARE_EAX)
RUNS = {
    "greetings": (0x0040453B, (0x00404531, *PUSH_BYTE)),
    "tune_openings": (0x00404217, (0x004041E9, *PUSH_BYTE)),
    "phrase_openings": (0x00404248, (0x0040423E, *PUSH_BYTE)),
    "wrong": (0x00404639, (0x0040462F, *PUSH_BYTE)),
    "praise": (0x00404608, (0x004045FE, *PUSH_BYTE)),
    "idle": (0x0040479C, (0x00404792, *PUSH_BYTE)),
}
LOAD_EDX_FROM_EBX = (bytes.fromhex("8d93"), 4)
LOAD_EAX_FROM_ESI = (bytes.fromhex("8d86"), 4)
ROUND_COUNT = (0x004042AF, *PUSH_BYTE)
ROUND_ROWS = {
    "round_remarks": (0x00404395, *clip_tables.LOAD_EAX_FROM_EBX),
    "round_answers": (0x004043F0, *LOAD_EDX_FROM_EBX),
    "round_gestures": (0x00404411, *clip_tables.ADD_EBX),
}
NOTE_GESTURES = (0x00403F21, *LOAD_EAX_FROM_ESI)
CLOSING_GESTURE_VA = 0x004043D1
PLAYING_TRACK_VA = 0x00403568
NOTE_SOUND_ROWS = {
    "note_sounds": ((0x0040357A, *clip_tables.LOAD_EAX_FROM_EBX), (0x0040358F, *COMPARE_EBX)),
    "wrong_sounds": ((0x00403596, *clip_tables.LOAD_EAX_FROM_EBX), (0x004035AB, *COMPARE_EBX)),
}
GAP_SOUND_VA = 0x004035B0
VOICE_LISTS = ("first_visit", "help", *RUNS, "round_remarks", "round_answers")
GESTURE_LISTS = ("round_gestures", "note_gestures")


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    round_count = table_readers.read_code_immediate(image, *ROUND_COUNT)
    return {
        "tunes": read_tunes(image, resource_index[entries.TEXT][str(texts.MELODY_ID)]),
        "first_visit": [key(address) for address in FIRST_VISIT_VAS],
        **{name: table_readers.read_voice_run(image, run) for name, run in RUNS.items()},
        "held_back_opening": table_readers.read_code_immediate(image, *HELD_BACK_OPENING),
        **{name: read_run(image, row, round_count) for name, row in ROUND_ROWS.items()},
        "closing_gesture": key(CLOSING_GESTURE_VA),
        "note_gestures": read_run(image, NOTE_GESTURES, NOTE_COUNT),
        "playing_track": key(PLAYING_TRACK_VA),
        "help": [key(address) for address in HELP_VAS],
        **{
            name: read_run(image, row, table_readers.read_code_immediate(image, *count))
            for name, (row, count) in NOTE_SOUND_ROWS.items()
        },
        "gap_sound": key(GAP_SOUND_VA),
    }


def read_run(image, row, count):
    return table_readers.key_run(table_readers.read_code_immediate(image, *row), count)


def read_tunes(image, payload):
    melodies = [list(notes) for notes in texts.read_melodies(payload)]
    clip_tables.require_count(image, LAST_TUNE_VA, TUNE_COUNT - 1, COMPARE_EAX)
    if len(melodies) != TUNE_COUNT * PHRASE_COUNT:
        raise DataTableError(f"{len(melodies)} phrases do not make {TUNE_COUNT} tunes")
    tunes = []
    for phrases, address in zip(itertools.batched(melodies, PHRASE_COUNT), read_tune_cases(image), strict=True):
        title = table_readers.read_code_immediate(image, address, *LOAD_TITLE)
        song = table_readers.read_code_immediate(image, address + SONG_DISTANCE, *LOAD_SONG)
        tunes.append({"phrases": list(phrases), "title": str(title), "song": str(song)})
    return tunes


def read_tune_cases(image):
    layout = struct.Struct(f"<{TUNE_COUNT}I")
    cases = table_readers.require_section(
        image, table_readers.read_code_immediate(image, *TUNE_CASES), table_readers.CODE_SECTION
    )
    return layout.unpack(image.read_bytes(cases, layout.size))


def voices_of(table):
    clips = {clip for name in VOICE_LISTS for clip in table[name]}
    return clips.union(*({tune["title"], tune["song"]} for tune in table["tunes"]))


def gestures_of(table):
    return {table["closing_gesture"], table["playing_track"]}.union(*(table[name] for name in GESTURE_LISTS))


def effects_of(table):
    return {table["gap_sound"], *table["note_sounds"], *table["wrong_sounds"]}


def resource_keys_of(table):
    return {
        entries.SOUND: effects_of(table),
        entries.SPEECH: voices_of(table),
        entries.TRACK: gestures_of(table),
    }


def validate(table, resource_index):
    tunes = table["tunes"]
    for name in ("title", "song"):
        if len({tune[name] for tune in tunes}) != len(tunes):
            raise DataTableError(f"two tunes share a {name}")
    for notes in itertools.chain(*(tune["phrases"] for tune in tunes)):
        if not notes or min(notes) < 0 or max(notes) >= NOTE_COUNT:
            raise DataTableError(f"the phrase {notes} does not fit {NOTE_COUNT} keys")
    for name in NOTE_SOUND_ROWS:
        if len(table[name]) != NOTE_COUNT:
            raise DataTableError(f"{name} has {len(table[name])} sounds, expected {NOTE_COUNT}")
    if table["held_back_opening"] not in range(len(table["tune_openings"])):
        raise DataTableError(f"the held back opening {table['held_back_opening']} does not exist")
