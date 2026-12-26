from pipeline.games.rrs import compositions, sequences
from pipeline.games.rrs.table_readers import (
    PUSH_BYTE,
    DataTableError,
    collect_keys,
    read_code_immediate,
    read_counted_words,
    read_pointers,
    read_rows,
    read_table,
    resource_key,
    sound_keys,
    speech_steps,
)

FILES = ("SWMUSIC", "SAMSWSP", "SWDATA")
ROOM_COUNT = 30
PLACE_TABLE_VA = 0x00487674
PLACE_COLUMN_COUNT = 4
FACES_LEFT_FLAG = 0x01
LEVELS_UP_BY_FLAGS = {0x00: 0, 0x40: 1, 0xC0: 2}
ROOM_TABLE_VA = 0x00489854
ROOM_COLUMN_COUNT = 5
RULE_LINE_VAS = (0x004897DC, 0x00489764)
HOW_TO_LINES_VA = 0x00487638
PRAISE_LINES_VA = 0x00487650
HURT_SOUNDS_VA = 0x0048765C
HURT_COUNTS = ((0x004476DD, *PUSH_BYTE), (0x004477B2, *PUSH_BYTE))
BONUS_FIRST_SHEET = (0x00449D7F, bytes.fromhex("6681c2"), 2)
BONUS_SHEET_STEP = 2
BONUS_SHEET_COUNT = 5
TILES_PER_SHEET = 20
TILE_REGIONS = range(100, 500)
SLOTS_PER_PLACING = 100


def read_tables(image, loaded):
    return {
        "skillway": {
            "places": read_places(image, loaded),
            "rooms": read_rooms(image, loaded),
            "how_to_lines": _lines(loaded, read_counted_words(image, HOW_TO_LINES_VA)),
            "praise_lines": _lines(loaded, read_counted_words(image, PRAISE_LINES_VA)),
            "hurt_sounds": read_hurt_sounds(image, loaded),
            "bonus_sheets": read_bonus_sheets(image, loaded),
        }
    }


def read_ui_strings(image, loaded):
    return {}


def _lines(loaded, words):
    return [speech_steps(loaded, FILES, [word], {}) if word else None for word in words]


def room_file(room):
    return f"SW{room + 1:02d}"


def read_places(image, loaded):
    places = []
    rows = read_rows(image, PLACE_TABLE_VA, ROOM_COUNT, PLACE_COLUMN_COUNT, "H")
    for index, (room, composition, flags, music) in enumerate(rows):
        level_flags = flags & ~FACES_LEFT_FLAG
        if level_flags not in LEVELS_UP_BY_FLAGS:
            raise DataTableError(f"skillway place {index} has the flags 0x{flags:X}")
        places.append(
            {
                "room": room,
                "start_composition": resource_key(loaded, (*FILES, room_file(room)), "COMB", composition),
                "faces_left": bool(flags & FACES_LEFT_FLAG),
                "levels_up": LEVELS_UP_BY_FLAGS[level_flags],
                "music": resource_key(loaded, FILES, "WAVE", music),
            }
        )
    return places


def read_rooms(image, loaded):
    line_lists = [read_pointers(image, address, ROOM_COUNT) for address in RULE_LINE_VAS]
    rooms = []
    for index, row in enumerate(read_rows(image, ROOM_TABLE_VA, ROOM_COUNT, ROOM_COLUMN_COUNT, "i")):
        skill, picture_count, tile_count, second_tiles, first_tiles = row
        rules = [
            {
                "tiles": resource_key(loaded, FILES, "ASEQ", tiles),
                "lines": _lines(loaded, read_counted_words(image, pointers[index])),
            }
            for tiles, pointers in zip((first_tiles, second_tiles), line_lists, strict=True)
        ]
        rooms.append({"skill": skill, "picture_count": picture_count, "tile_count": tile_count, "rules": rules})
    return rooms


def read_hurt_sounds(image, loaded):
    counts = {read_code_immediate(image, *site) for site in HURT_COUNTS}
    if len(counts) != 1:
        raise DataTableError(f"the two falls draw from different counts of sounds: {sorted(counts)}")
    return sound_keys(loaded, FILES, read_table(image, HURT_SOUNDS_VA, counts.pop()))


def read_bonus_sheets(image, loaded):
    first = read_code_immediate(image, *BONUS_FIRST_SHEET)
    return [
        resource_key(loaded, FILES, "ASEQ", first + index * BONUS_SHEET_STEP) for index in range(BONUS_SHEET_COUNT)
    ]


def validate(tables, loaded):
    skillway = tables["skillway"]
    if [place["room"] for place in skillway["places"]] != tables["skillway_entrance"]["room_order"]:
        raise DataTableError("the skillway places and the entrance name the rooms in a different order")
    _validate_keys(skillway, loaded)
    for place in skillway["places"]:
        if not place["start_composition"].startswith(f"{room_file(place['room'])}:"):
            raise DataTableError(f"room {place['room']} starts in {place['start_composition']}")
    for index, room in enumerate(skillway["rooms"]):
        _validate_pictures(index, room, loaded)
        for rule in room["rules"]:
            if None in rule["lines"]:
                raise DataTableError(f"room {index} has a silent rule line")
    for key in sorted({rule["tiles"] for room in skillway["rooms"] for rule in room["rules"]}):
        _validate_tile_sheet(key, loaded)


def _validate_keys(skillway, loaded):
    found = collect_keys(
        {
            "compositions": [place["start_composition"] for place in skillway["places"]],
            "sounds": skillway["hurt_sounds"],
            "sequences": skillway["bonus_sheets"]
            + [rule["tiles"] for room in skillway["rooms"] for rule in room["rules"]],
        }
    )
    for kind, keys in found.items():
        missing = sorted(keys - loaded["resources"][kind].keys())
        if missing:
            raise DataTableError(f"{len(missing)} skillway {kind} missing, first {missing[:5]}")


def _validate_pictures(index, room, loaded):
    prefix = f"{room_file(index)}:"
    pictures = [blob for key, blob in loaded["resources"]["COMB"].items() if key.startswith(prefix)]
    if len(pictures) != room["picture_count"]:
        raise DataTableError(f"room {index} has {len(pictures)} pictures instead of {room['picture_count']}")
    slots = sorted(
        row["number"] % SLOTS_PER_PLACING
        for blob in pictures
        for row in compositions.parse(blob)["rows"]
        if row["kind"] == compositions.REGION and row["number"] in TILE_REGIONS
    )
    if slots != list(range(room["tile_count"])):
        raise DataTableError(f"room {index} does not hold each of its {room['tile_count']} tile slots once")


def _validate_tile_sheet(key, loaded):
    events = sequences.parse(loaded["resources"]["ASEQ"][key])["tracks"][0]
    tiles = [event["code"] for event in events[1 : TILES_PER_SHEET + 1]]
    if events[0]["code"] >= 0 or len(tiles) != TILES_PER_SHEET or min(tiles) < 0:
        raise DataTableError(f"tile sheet {key} does not hold {TILES_PER_SHEET} tiles after a pause")
