from pipeline.games.rrf import animations, entries, resources, table_readers
from pipeline.games.rrf.table_readers import COMPARE_EAX, COMPARE_EBX, PUSH_BYTE, DataTableError

ACTIVITY_STATES = {
    "missing_words": 6,
    "word_blends": 7,
    "word_problems": 10,
    "coin_counter": 11,
    "animal_riddles": 14,
    "board_measure": 15,
    "missing_notes": 18,
    "picture_painting": 19,
}
FIRST_ROUND_STATE = 6
ROUND_CLASS_VA = 0x00422AB3
ROUND_HANDLER_VA = 0x00422AC1
ROUND_HANDLERS = {
    0x00422ACD: {
        "rounds": (0x00422ACD, *COMPARE_EAX),
        "level_3": (0x00422AD8, *COMPARE_EAX),
        "level_2": (0x00422AE6, bytes.fromhex("487e2d"), 2),
    },
    0x00422AF2: {
        "rounds": (0x00422AF2, *COMPARE_EAX),
        "level_3": (0x00422AFD, *COMPARE_EAX),
        "level_2": (0x00422B0B, bytes.fromhex("85c07e07"), 1),
    },
}
CLOCK_NUMBERS = {
    "total_rounds": (0x00422A37, *COMPARE_EAX),
    "final_hour": (0x00422A3C, bytes.fromhex("803d80ce4300"), 1),
    "halfway_rounds": (0x0041F354, *COMPARE_EAX),
}
HOUR_SHIFT = (0x00424291, bytes.fromhex("c1fb"), 1)
HOUR_MOVIE_VA = 0x0043CEC8
CLOCK_VOICE_VAS = {"empty_voice": 0x0041F30D, "first_visit_voice": 0x0041F33A}
CLOCK_VOICE_RUNS = {
    "early_voices": (0x0041F374, (0x0041F36A, *PUSH_BYTE)),
    "late_voices": (0x0041F3A5, (0x0041F39B, *PUSH_BYTE)),
}
CLOCK_MUSIC_VA = 0x0041ECAB
CLOCK_MARKS = {
    "board_measure": (0x0041EFB7, 0x0041EC2B, 0x0041F2B8),
    "animal_riddles": (0x0041EFC7, 0x0041EC1B, 0x0041F279),
    "word_problems": (0x0041EFD7, 0x0041EC7B, 0x0041F23A),
    "missing_notes": (0x0041EFE7, 0x0041EC4B, 0x0041F1FB),
    "coin_counter": (0x0041EFF7, 0x0041EC3B, 0x0041F1BC),
    "word_blends": (0x0041F007, 0x0041EC6B, 0x0041F17D),
    "missing_words": (0x0041F017, 0x0041EC5B, 0x0041F13E),
}
PICTURE_MARKS = {
    "animal_riddles": (0x0042402C, 0x0042402E),
    "board_measure": (0x0042403B, 0x0042403D),
    "word_problems": (0x0042404A, 0x0042404C),
    "coin_counter": (0x00424059, 0x0042405B),
    "missing_notes": (0x00424068, 0x0042406A),
    "missing_words": (0x0042407C, 0x0042407E),
    "word_blends": (0x0042408B, 0x0042408D),
}
DRAWING_ACTIVITY = "picture_painting"
DRAWING_ANIMATION_VA = 0x00423F81
DRAWING_COUNT = (0x00423FC7, *COMPARE_EBX)
DRAWING_FRAME_CODE = (0x00423F9B, bytes.fromhex("85db7507b801000000eb0b83fb01750433c0"))
DRAWING_FRAMES = [1, 0, 2, 3]


def read_tables(image, resource_index):
    return {"progress_clock": read_progress_clock(image)}


def read_ui_strings(image, resource_index):
    return {}


def read_activity_rounds(image):
    round_rules = {}
    for handler, rows in ROUND_HANDLERS.items():
        rounds = table_readers.read_code_immediate(image, *rows["rounds"])
        level_3 = table_readers.read_code_immediate(image, *rows["level_3"]) + 1
        address, code, level_2 = rows["level_2"]
        table_readers.require_code(image, address, code)
        round_rules[handler] = {"rounds": rounds, "level_2_rounds": level_2, "level_3_rounds": level_3}
    activities = []
    for name, state in ACTIVITY_STATES.items():
        handler = table_readers.read_handler(image, ROUND_CLASS_VA, ROUND_HANDLER_VA, state - FIRST_ROUND_STATE)
        if handler not in round_rules:
            raise DataTableError(f"{name} counts rounds at 0x{handler:08X}")
        activities.append({"activity": name, **round_rules[handler]})
    return activities


def require_activity(image, address, name):
    state = table_readers.read_code_immediate(image, address, *PUSH_BYTE)
    if state != ACTIVITY_STATES[name]:
        raise DataTableError(f"0x{address:08X} counts state {state}, expected {name}")


def read_clock_marks(image):
    marks = []
    for name, (state_address, animation_address, voice_address) in CLOCK_MARKS.items():
        require_activity(image, state_address, name)
        marks.append(
            {
                "activity": name,
                "animation": table_readers.read_key(image, animation_address),
                "voice": table_readers.read_key(image, voice_address),
            }
        )
    return marks


def read_picture_marks(image):
    marks = []
    for name, (state_address, animation_address) in PICTURE_MARKS.items():
        require_activity(image, state_address, name)
        marks.append({"activity": name, "animation": table_readers.read_key(image, animation_address)})
    return marks


def read_drawing_marks(image):
    table_readers.require_code(image, *DRAWING_FRAME_CODE)
    count = table_readers.read_code_immediate(image, *DRAWING_COUNT)
    if count != len(DRAWING_FRAMES):
        raise DataTableError(f"{count} drawings, expected {len(DRAWING_FRAMES)}")
    return {
        "activity": DRAWING_ACTIVITY,
        "animation": table_readers.read_key(image, DRAWING_ANIMATION_VA),
        "slot_frames": list(DRAWING_FRAMES),
    }


def read_progress_clock(image):
    numbers = table_readers.read_numbers(image, CLOCK_NUMBERS)
    return {
        **numbers,
        "rounds_per_hour": 1 << table_readers.read_code_immediate(image, *HOUR_SHIFT),
        "activities": read_activity_rounds(image),
        "hour_movies": [
            table_readers.read_movie(image, HOUR_MOVIE_VA, hour) for hour in range(1, numbers["final_hour"] + 1)
        ],
        "music": table_readers.read_key(image, CLOCK_MUSIC_VA),
        **{name: table_readers.read_key(image, address) for name, address in CLOCK_VOICE_VAS.items()},
        **{name: table_readers.read_voice_run(image, run) for name, run in CLOCK_VOICE_RUNS.items()},
        "clock_marks": read_clock_marks(image),
        "picture_marks": read_picture_marks(image),
        "picture_drawings": read_drawing_marks(image),
    }


def resource_keys_of(tables):
    clock = tables["progress_clock"]
    marks = clock["clock_marks"]
    return {
        entries.ANIMATION: {mark["animation"] for mark in marks + clock["picture_marks"] + [clock["picture_drawings"]]},
        entries.SPEECH: {
            clock["empty_voice"],
            clock["first_visit_voice"],
            *clock["early_voices"],
            *clock["late_voices"],
            *(mark["voice"] for mark in marks),
        },
        entries.SOUND: {clock["music"]},
        resources.MOVIE: set(clock["hour_movies"]),
    }


def validate(tables, resource_index):
    clock = tables["progress_clock"]
    rounds = {row["activity"]: row["rounds"] for row in clock["activities"]}
    if sum(rounds.values()) != clock["total_rounds"]:
        raise DataTableError(f"activities give {sum(rounds.values())} rounds, the clock needs {clock['total_rounds']}")
    if clock["final_hour"] * clock["rounds_per_hour"] != clock["total_rounds"]:
        raise DataTableError(f"{clock['final_hour']} hours do not take {clock['total_rounds']} rounds")
    if len(set(clock["hour_movies"])) != clock["final_hour"]:
        raise DataTableError("two hours share a movie")
    for row in clock["activities"]:
        if not row["level_2_rounds"] < row["level_3_rounds"] < row["rounds"]:
            raise DataTableError(f"{row['activity']} raises its level out of order")
    for mark in clock["clock_marks"] + clock["picture_marks"] + [clock["picture_drawings"]]:
        frames = animations.frame_count(resource_index[entries.ANIMATION][mark["animation"]])
        if frames != rounds[mark["activity"]]:
            raise DataTableError(f"{mark['animation']} has {frames} marks for {rounds[mark['activity']]} rounds")
