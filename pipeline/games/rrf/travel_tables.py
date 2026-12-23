from pipeline.games.rrf import entries, resources, table_readers
from pipeline.games.rrf.table_readers import COMPARE_EAX, PUSH_BYTE, DataTableError

MOVE_ESI = (bytes.fromhex("be"), 4)
FINAL_HOUR = (0x00422A63, bytes.fromhex("b8"), 4)

PLACES = {
    "treehouse": {
        "state": (0x00420E55, *MOVE_ESI),
        "slot": (0x00420E32, *PUSH_BYTE),
        "movie": 0x00420E34,
        "music": 0x004202C1,
        "farewell": 0x004202ED,
        "greeting": 0x0041FF73,
        "return_voices": (0x0041FFA1, (0x0041FF97, *PUSH_BYTE)),
    },
    "store": {
        "state": (0x00420E8E, *MOVE_ESI),
        "slot": (0x00420E6B, *PUSH_BYTE),
        "movie": 0x00420E6D,
        "music": 0x0042034A,
        "farewell": 0x00420376,
        "greeting": 0x0041FFC6,
        "return_voices": (0x0041FFF4, (0x0041FFEA, *PUSH_BYTE)),
    },
    "workshop": {
        "state": (0x00420F00, *MOVE_ESI),
        "slot": (0x00420EDD, *PUSH_BYTE),
        "movie": 0x00420EDF,
        "music": 0x0042044B,
        "farewell": 0x00420477,
        "greeting": 0x0042006C,
        "return_voices": (0x0042009A, (0x00420090, *PUSH_BYTE)),
    },
    "studio": {
        "state": (0x00420EC7, *MOVE_ESI),
        "slot": (0x00420EA4, *PUSH_BYTE),
        "movie": 0x00420EA6,
        "music": 0x004203D2,
        "farewell": 0x004203FE,
        "greeting": 0x00420019,
        "return_voices": (0x00420047, (0x0042003D, *PUSH_BYTE)),
    },
}
STATES_PER_PLACE = 4
ARRIVAL_CLASS_VA = 0x00420A63
ARRIVAL_HANDLER_VA = 0x00420A77
ARRIVAL_HANDLERS = {
    0x00420A8F: (0x00420AB4, 0x00420AB6),
    0x00420AC8: (0x00420AED, 0x00420AEF),
    0x00420B6D: (0x00420B92, 0x00420B94),
    0x00420B37: (0x00420B5C, 0x00420B5E),
    0x00420B01: (0x00420B26, 0x00420B28),
}
DRAWING_POSITION_VA = 0x0043CA71
INSIDE_TRIP = {
    "place": "studio",
    "slot": (0x00420A07, *PUSH_BYTE),
    "movie": 0x00420A09,
    "music": 0x004209DB,
}
CLOCK_FAREWELL_VA = 0x00420498
CLOCK_GREETING_VA = 0x004200BC
HUB_MUSIC_VA = 0x0041F9E6
HUB_FIRST_VISIT_VA = 0x004200E4
HUB_WELCOME_VOICES = (0x00420114, (0x0042010A, *PUSH_BYTE))
HUB_HINT_VOICES = (0x0042023B, (0x00420203, *COMPARE_EAX))
HOURS_LEFT_VOICE_VA = 0x00420158
HOURS_LEFT_ODDS = (0x0042012D, *PUSH_BYTE)


def read_tables(image, resource_index):
    return {"travel": read_travel(image), "hub_voices": read_hub_voices(image)}


def read_ui_strings(image, resource_index):
    return {}


def read_arrivals(image, first_state):
    arrivals = []
    for state in range(first_state, first_state + STATES_PER_PLACE):
        handler = table_readers.read_handler(image, ARRIVAL_CLASS_VA, ARRIVAL_HANDLER_VA, state)
        if handler not in ARRIVAL_HANDLERS:
            raise DataTableError(f"state {state} arrives through 0x{handler:08X}")
        slot_address, movie_address = ARRIVAL_HANDLERS[handler]
        arrivals.append(
            {
                "slot": table_readers.read_code_immediate(image, slot_address, *PUSH_BYTE),
                "movie": table_readers.read_pushed_movie(image, movie_address),
                "music": table_readers.read_key(image, handler),
            }
        )
    return arrivals


def read_travel(image):
    position_values = table_readers.read_int_table(image, DRAWING_POSITION_VA, 2 * len(PLACES))
    places = []
    for index, (name, row) in enumerate(PLACES.items()):
        state = table_readers.read_code_immediate(image, *row["state"])
        if state != STATES_PER_PLACE * (index + 1):
            raise DataTableError(f"{name} opens state {state}")
        slot = table_readers.read_code_immediate(image, *row["slot"])
        arrivals = read_arrivals(image, state)
        if {arrival["slot"] for arrival in arrivals} != {slot}:
            raise DataTableError(f"{name} shows drawing {slot} going out, another coming back")
        if len({arrival["movie"] for arrival in arrivals[1:]}) != 1 or len({arrival["music"] for arrival in arrivals}) != 1:
            raise DataTableError(f"{name} has more than one way back from inside")
        places.append(
            {
                "place": name,
                "drawing_slot": slot,
                "drawing_position": position_values[2 * slot : 2 * slot + 2],
                "outbound_movie": table_readers.read_pushed_movie(image, row["movie"]),
                "outbound_music": table_readers.read_key(image, row["music"]),
                "farewell_track": table_readers.read_key(image, row["farewell"]),
                "return_movie_first_screen": arrivals[0]["movie"],
                "return_movie_inside": arrivals[1]["movie"],
                "return_music": arrivals[0]["music"],
                "greeting_track": table_readers.read_key(image, row["greeting"]),
                "return_voices": table_readers.read_voice_run(image, row["return_voices"]),
            }
        )
    return {
        "places": places,
        "inside_trip": {
            "place": INSIDE_TRIP["place"],
            "drawing_slot": table_readers.read_code_immediate(image, *INSIDE_TRIP["slot"]),
            "movie": table_readers.read_pushed_movie(image, INSIDE_TRIP["movie"]),
            "music": table_readers.read_key(image, INSIDE_TRIP["music"]),
        },
        "clock_farewell_track": table_readers.read_key(image, CLOCK_FAREWELL_VA),
        "clock_greeting_track": table_readers.read_key(image, CLOCK_GREETING_VA),
    }


def read_hub_voices(image):
    final_hour = table_readers.read_code_immediate(image, *FINAL_HOUR)
    return {
        "music": table_readers.read_key(image, HUB_MUSIC_VA),
        "first_visit": table_readers.read_key(image, HUB_FIRST_VISIT_VA),
        "welcome": table_readers.read_voice_run(image, HUB_WELCOME_VOICES),
        "hints": table_readers.read_voice_run(image, HUB_HINT_VOICES),
        "hours_left": table_readers.read_key_run(image, HOURS_LEFT_VOICE_VA, final_hour, 1),
        "hours_left_odds": table_readers.read_code_immediate(image, *HOURS_LEFT_ODDS),
    }


def resource_keys_of(tables):
    travel = tables["travel"]
    voices = tables["hub_voices"]
    places = travel["places"]
    inside = travel["inside_trip"]
    movie_fields = ("outbound_movie", "return_movie_first_screen", "return_movie_inside")
    return {
        resources.MOVIE: {inside["movie"], *(place[field] for place in places for field in movie_fields)},
        entries.SOUND: {
            inside["music"],
            voices["music"],
            *(place[field] for place in places for field in ("outbound_music", "return_music")),
        },
        entries.TRACK: {
            travel["clock_farewell_track"],
            travel["clock_greeting_track"],
            *(place[field] for place in places for field in ("farewell_track", "greeting_track")),
        },
        entries.SPEECH: {
            voices["first_visit"],
            *voices["welcome"],
            *voices["hints"],
            *voices["hours_left"],
            *(voice for place in places for voice in place["return_voices"]),
        },
    }


def validate(tables, resource_index):
    places = tables["travel"]["places"]
    inside = tables["travel"]["inside_trip"]
    if sorted(place["drawing_slot"] for place in places) != list(range(len(places))):
        raise DataTableError("two places share a drawing slot")
    slots = {place["place"]: place["drawing_slot"] for place in places}
    if slots[inside["place"]] != inside["drawing_slot"]:
        raise DataTableError(f"the inside trip shows drawing {inside['drawing_slot']}")
    if len(tables["hub_voices"]["hours_left"]) != tables["progress_clock"]["final_hour"]:
        raise DataTableError("the hub does not have a voice for every hour")
