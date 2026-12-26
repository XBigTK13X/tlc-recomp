from pipeline.games.rrs.table_readers import (
    COMPARE_AX,
    MOVE_DI,
    PUSH_BYTE,
    PUSH_DWORD,
    DataTableError,
    read_code_immediate,
    read_counted_pointers,
    read_pointer_list,
    read_pointers,
    read_rows,
    read_string,
    read_table,
    read_word_list,
    resource_key,
    sound_keys,
    speech_steps,
)

ACTIVITY_COUNT = 12
RUNWAY_COUNT = 12
SKILLWAY_ROOM_COUNT = 30
MIRROR_COUNT = 12

WORLD_FILES = ("TURRET", "DUNSPCH", "WORLD")
WORLD_CUES = {-110: "sam", -120: "visitor", -122: "visitor_leaves"}
WORLD_MUSIC = (0x00440A78, *PUSH_DWORD)
WORLD_COMPOSITION = (0x004403F9, bytes.fromhex("05"), 4)
WORLD_VIEW_COUNT = 6
WORLD_DOOR_VA = 0x00486A3E
WORLD_DOOR_COLUMNS = ("skillway_position", "runway", "play_order_position", "mirror", "activity")
WORLD_FIRST_DOOR_REGION = 1001
WORLD_DOOR_BOUNDS = {
    "first_part_end": (0x0043F263, *COMPARE_AX),
    "second_part_start": (0x0043F26D, *COMPARE_AX),
    "second_part_end": (0x0043F273, *COMPARE_AX),
    "third_part_start": (0x0043F27D, *COMPARE_AX),
}
WORLD_CLOSED_DOORS = (
    {"sound": (0x0043F34C, *MOVE_DI)},
    {"sound": (0x0043F355, *MOVE_DI)},
    {"sound": (0x0043F36D, *MOVE_DI), "later_sound": (0x0043F364, *MOVE_DI)},
    {"sequence": (0x0043F388, *PUSH_DWORD), "later_sound": (0x0043F37F, *MOVE_DI)},
    {"sequence": (0x0043F3B6, *PUSH_DWORD), "later_sound": (0x0043F3B0, *MOVE_DI)},
    {"sound": (0x0043F3D2, *MOVE_DI)},
    {"sequence": (0x0043F3E7, *PUSH_DWORD), "later_sound": (0x0043F3E1, *MOVE_DI)},
    {"sequence": (0x0043F403, *PUSH_DWORD)},
    {"sequence": (0x0043F415, *PUSH_DWORD)},
)
WORLD_FIRST_VISIT_VA = 0x0048699C
WORLD_VISITOR_ARRIVES_VA = 0x004869A6
WORLD_SAM_LINES_VA = 0x0048697C
WORLD_VISITOR_LINES_VA = 0x004869E8
WORLD_NOT_STARTED_BY_SPACE_VA = 0x00486A26

ROOM_TABLE_VA = 0x00482030
ROOM_COUNT = 15
ROOM_STRIDE = 16
TOWER_ROOM_COUNT = 3
ROOM_KINDS = {"JPICSPCH": "journal", "EMSPCH": "email", "SCSPCH": "science"}
ROOM_CUES = {-110: "sam", -122: "visitor_leaves", -130: "visitor"}
ROOM_INTRODUCTIONS_VA = 0x00481D90
ROOM_CHOICES_VAS = {
    "greetings": 0x00481E1C,
    "reminders": 0x00481EA4,
    "sam_lines": 0x00481F6C,
    "unfinished_lines": 0x00481FCC,
}
ROOM_KINDS_WITH_UNFINISHED_WORK = ("email", "journal")
ROOM_SAM_AFTER_COUNT_VA = 0x0048201C
ROOM_REWARD_VA = 0x00481FFC
ROOM_BUSY_COUNT = (0x0042523B, *PUSH_BYTE)
ROOM_BUSY_FIRST_SOUND = (0x00425250, bytes.fromhex("6605"), 2)
ROOM_REWARD_CLICKED_VA = 0x00481EE8

RUNWAY_FILES = ("RUNWAYSP", "RWANTE")
RUNWAY_CUES = {-101: "host", -102: "prop", -110: "sam"}
RUNWAY_PLACE_COUNT = (0x004419D3, bytes.fromhex("b9"), 4)
RUNWAY_LATE_FROM = (0x004419E4, bytes.fromhex("837d0c"), 1)
RUNWAY_COMPOSITION = (0x00441C60, bytes.fromhex("05"), 4)
RUNWAY_GREETINGS_VA = 0x00486D20
RUNWAY_INSTRUCTIONS_VA = 0x00486DEC
RUNWAY_REMINDERS_VA = 0x0048701C
RUNWAY_OBJECT_LINES_VA = 0x00487084
RUNWAY_OBJECT_COUNT = 9
RUNWAY_FIRST_OBJECT = 21051
VISIT_COUNT = 2
STAGE_COUNT = 2

SKILLWAY_FILES = ("SKLWAYSP", "SAMSWSP", "SWANTE")
SKILLWAY_CUES = {-110: "sam", -113: "prop", -115: "second_host", -120: "first_host"}
SKILLWAY_COMPOSITION = (0x0044C59A, *PUSH_DWORD)
SKILLWAY_ORDER_VA = 0x00489064
SKILLWAY_INTRODUCTION_VAS = (0x004881EC, 0x00488174)
SKILLWAY_REMINDER_VAS = (0x00488FD0, 0x00488F58)


def read_tables(image, loaded):
    return {
        "world": read_world(image, loaded),
        "activity_rooms": read_activity_rooms(image, loaded),
        "room_speech": read_room_speech(image, loaded),
        "runway_entrance": read_runway_entrance(image, loaded),
        "skillway_entrance": read_skillway_entrance(image, loaded),
    }


def read_ui_strings(image, loaded):
    return {}


def read_speech(image, loaded, files, cues, address):
    return speech_steps(loaded, files, read_word_list(image, address), cues)


def read_speeches(image, loaded, files, cues, addresses):
    return [read_speech(image, loaded, files, cues, address) for address in addresses]


def read_world(image, loaded):
    def speech(address):
        return read_speech(image, loaded, WORLD_FILES, WORLD_CUES, address)

    def speeches(address):
        return [speech(pointer) for pointer in read_pointer_list(image, address)]

    first_view = read_code_immediate(image, *WORLD_COMPOSITION)
    return {
        "compositions": [
            resource_key(loaded, WORLD_FILES, "COMB", first_view + view) for view in range(WORLD_VIEW_COUNT)
        ],
        "music": resource_key(loaded, WORLD_FILES, "WAVE", read_code_immediate(image, *WORLD_MUSIC)),
        "doors": read_world_doors(image, loaded),
        "first_visit": speech(WORLD_FIRST_VISIT_VA),
        "visitor_arrives": speech(WORLD_VISITOR_ARRIVES_VA),
        "sam_lines": speeches(WORLD_SAM_LINES_VA),
        "visitor_lines": speeches(WORLD_VISITOR_LINES_VA),
        "sequences_not_started_by_space": [
            resource_key(loaded, WORLD_FILES, "ASEQ", number)
            for number in read_word_list(image, WORLD_NOT_STARTED_BY_SPACE_VA)
        ],
    }


def read_world_doors(image, loaded):
    bounds = {name: read_code_immediate(image, *site) for name, site in WORLD_DOOR_BOUNDS.items()}
    parts = {
        0: (0, bounds["first_part_end"] - 1),
        4: (bounds["second_part_start"], bounds["second_part_end"] - 1),
        8: (bounds["third_part_start"], ACTIVITY_COUNT),
    }
    doors = []
    rows = read_rows(image, WORLD_DOOR_VA, len(WORLD_CLOSED_DOORS), len(WORLD_DOOR_COLUMNS))
    for index, (row, closed_sites) in enumerate(zip(rows, WORLD_CLOSED_DOORS, strict=True)):
        fields = dict(zip(WORLD_DOOR_COLUMNS, row, strict=True))
        door = {"region": WORLD_FIRST_DOOR_REGION + index, "closed": _closed_door(image, loaded, closed_sites)}
        if fields["activity"] in parts:
            door["leads_to"] = fields
            door["open_from_stage"], door["open_to_stage"] = parts[fields["activity"]]
        elif fields["activity"] >= 0:
            raise DataTableError(f"world door {index} leads to activity {fields['activity']}")
        doors.append(door)
    return doors


def _closed_door(image, loaded, sites):
    closed = {}
    for name, site in sites.items():
        type_name = "ASEQ" if name == "sequence" else "WAVE"
        key = resource_key(loaded, WORLD_FILES, type_name, read_code_immediate(image, *site))
        if name == "later_sound":
            closed["later"] = {"sound": key}
        else:
            closed[name] = key
    return closed


def _room_files(image, index):
    address = ROOM_TABLE_VA + index * ROOM_STRIDE
    pointers = (read_pointers(image, address, 1)[0], read_pointers(image, address + 12, 1)[0])
    return tuple(read_string(image, pointer).upper() for pointer in pointers)


def room_kind(files):
    if files[1] not in ROOM_KINDS:
        raise DataTableError(f"a room opens {files[1]}")
    return ROOM_KINDS[files[1]]


def read_activity_rooms(image, loaded):
    rooms = {"tower": [], "activities": []}
    for index in range(ROOM_COUNT):
        files = _room_files(image, index)
        composition, sam_left, sam_faces_left, music = read_table(image, ROOM_TABLE_VA + index * ROOM_STRIDE + 4, 4)
        room = {
            "composition": resource_key(loaded, files, "COMB", composition),
            "music": resource_key(loaded, files, "WAVE", music),
        }
        if index < TOWER_ROOM_COUNT:
            rooms["tower"].append(room)
            continue
        room["kind"] = room_kind(files)
        room["finished"] = {"composition": resource_key(loaded, files, "COMB", composition + 1)}
        room["sam_left"] = sam_left
        room["sam_faces_left"] = bool(sam_faces_left)
        rooms["activities"].append(room)
    return rooms


def read_room_speech(image, loaded):
    introductions = read_pointers(image, ROOM_INTRODUCTIONS_VA, ACTIVITY_COUNT)
    choices = {name: read_pointers(image, address, ACTIVITY_COUNT) for name, address in ROOM_CHOICES_VAS.items()}
    activities = []
    for activity in range(ACTIVITY_COUNT):
        files = _room_files(image, TOWER_ROOM_COUNT + activity)
        row = {"introduction": read_speech(image, loaded, files, ROOM_CUES, introductions[activity])}
        kind = room_kind(files)
        for name, pointers in choices.items():
            if name == "unfinished_lines" and kind not in ROOM_KINDS_WITH_UNFINISHED_WORK:
                continue
            lists = read_counted_pointers(image, pointers[activity])
            row[name] = read_speeches(image, loaded, files, ROOM_CUES, lists)
        reward_lines = read_counted_pointers(image, ROOM_REWARD_CLICKED_VA)
        row["reward_lines"] = read_speeches(image, loaded, files, ROOM_CUES, reward_lines)
        activities.append(row)
    busy_first = read_code_immediate(image, *ROOM_BUSY_FIRST_SOUND)
    busy_count = read_code_immediate(image, *ROOM_BUSY_COUNT)
    return {
        "activities": activities,
        "sam_lines_after_finishing": read_speeches(
            image, loaded, (), ROOM_CUES, read_counted_pointers(image, ROOM_SAM_AFTER_COUNT_VA)
        ),
        "reward": read_speech(image, loaded, (), ROOM_CUES, ROOM_REWARD_VA),
        "already_finished": {"sounds": sound_keys(loaded, (), range(busy_first, busy_first + busy_count))},
    }


def read_runway_entrance(image, loaded):
    def speech(address):
        return read_speech(image, loaded, RUNWAY_FILES, RUNWAY_CUES, address)

    def by_stage_and_visit(items, place):
        start = place * STAGE_COUNT * VISIT_COUNT
        return [items[start + stage * VISIT_COUNT :][:VISIT_COUNT] for stage in range(STAGE_COUNT)]

    place_count = read_code_immediate(image, *RUNWAY_PLACE_COUNT)
    line_count = place_count * STAGE_COUNT * VISIT_COUNT
    greetings = [speech(address) for address in read_pointers(image, RUNWAY_GREETINGS_VA, place_count * VISIT_COUNT)]
    instructions = [speech(address) for address in read_pointers(image, RUNWAY_INSTRUCTIONS_VA, line_count)]
    reminders = [
        [speech(pointer) for pointer in read_pointer_list(image, address)]
        for address in read_pointers(image, RUNWAY_REMINDERS_VA, line_count)
    ]
    objects = read_pointers(image, RUNWAY_OBJECT_LINES_VA, RUNWAY_OBJECT_COUNT)
    first_composition = read_code_immediate(image, *RUNWAY_COMPOSITION)
    return {
        "compositions": [
            resource_key(loaded, RUNWAY_FILES, "COMB", first_composition + runway) for runway in range(RUNWAY_COUNT)
        ],
        "late_from_runway": read_code_immediate(image, *RUNWAY_LATE_FROM),
        "places": [
            {
                "greetings": greetings[place * VISIT_COUNT :][:VISIT_COUNT],
                "instructions": by_stage_and_visit(instructions, place),
                "reminders": by_stage_and_visit(reminders, place),
            }
            for place in range(place_count)
        ],
        "object_lines": [
            {
                "sequence": resource_key(loaded, RUNWAY_FILES, "ASEQ", RUNWAY_FIRST_OBJECT + index),
                "speech": speech(address),
            }
            for index, address in enumerate(objects)
        ],
    }


def read_skillway_entrance(image, loaded):
    def speech(address):
        return read_speech(image, loaded, SKILLWAY_FILES, SKILLWAY_CUES, address)

    introductions = [read_pointers(image, address, SKILLWAY_ROOM_COUNT) for address in SKILLWAY_INTRODUCTION_VAS]
    reminders = [read_pointers(image, address, SKILLWAY_ROOM_COUNT) for address in SKILLWAY_REMINDER_VAS]
    return {
        "composition": resource_key(
            loaded, SKILLWAY_FILES, "COMB", read_code_immediate(image, *SKILLWAY_COMPOSITION)
        ),
        "room_order": read_table(image, SKILLWAY_ORDER_VA, SKILLWAY_ROOM_COUNT),
        "rooms": [
            {
                "rules": [
                    {
                        "introduction": speech(introductions[rule][room]),
                        "reminders": [speech(pointer) for pointer in read_pointer_list(image, reminders[rule][room])],
                    }
                    for rule in range(len(SKILLWAY_INTRODUCTION_VAS))
                ]
            }
            for room in range(SKILLWAY_ROOM_COUNT)
        ],
    }


def validate(tables, loaded):
    order = tables["skillway_entrance"]["room_order"]
    if sorted(order) != list(range(SKILLWAY_ROOM_COUNT)):
        raise DataTableError("the skillway order does not hold every room once")
    limits = {
        "skillway_position": SKILLWAY_ROOM_COUNT,
        "runway": RUNWAY_COUNT,
        "play_order_position": len(tables["play_order"]),
        "mirror": MIRROR_COUNT,
        "activity": ACTIVITY_COUNT,
    }
    for door in tables["world"]["doors"]:
        for name, value in door.get("leads_to", {}).items():
            if not 0 <= value < limits[name]:
                raise DataTableError(f"world door {door['region']} has {name} {value}")
