from pipeline.games.rrs import compositions, sequences
from pipeline.games.rrs.table_readers import (
    PUSH_BYTE,
    DataTableError,
    read_code_immediate,
    read_rows,
    read_table,
    resource_key,
    sound_keys,
)

FILES = ("RUNWAY", "RUNWAYSP", "RWMUSIC")
RUN_COUNT = 12
RUN_TABLE_VA = 0x0048933C
RUN_COLUMN_COUNT = 6
OFFSET_TABLE_VA = 0x004893CC
OFFSET_COLUMN_COUNT = 8
NO_OFFSET = -1
PICTURE_STEP = 3
PICTURE_COUNT = 11
SHAPE_COUNT = 9
FALL_PICTURE = 9
BARRIER_PICTURE = 10
FALL_COLUMN = 6
BARRIER_COLUMN = 7
OBSTACLE_LANES = {-1: [], 1: [0], 2: [1], 4: [2], 5: [0, 2], 7: [0, 1, 2]}

SET_GAP = (bytes.fromhex("c705a4024900"), 4)
SET_LENGTH = (bytes.fromhex("c705a8024900"), 4)
SET_SHIFT = (bytes.fromhex("66c745c8"), 2)
COMPARE_RUN = (bytes.fromhex("66837dca"), 1)
ADD_AX = (bytes.fromhex("6605"), 2)
ADD_EAX = (bytes.fromhex("05"), 4)
PART_COUNT = 3
PART_GAPS = ((0x00443355, *SET_GAP), (0x004433A6, *SET_GAP), (0x004433C7, *SET_GAP))
PART_LENGTHS = ((0x0044335F, *SET_LENGTH), (0x004433B0, *SET_LENGTH), (0x004433D1, *SET_LENGTH))
PART_SHIFTS = ((0x00443399, *SET_SHIFT), (0x004433BA, *SET_SHIFT), (0x004433DB, *SET_SHIFT))
PART_LAST_RUNS = ((0x0044339F, *COMPARE_RUN), (0x004433C0, *COMPARE_RUN))
FIRST_BACKDROPS = ((0x00443494, *ADD_AX), (0x0044349D, *ADD_AX))
FIRST_ROAD = (0x00443723, *ADD_AX)
FIRST_MUSIC = (0x00443A75, *ADD_EAX)
FIRST_PICTURES = tuple((address, *ADD_EAX) for address in (0x0044D48D, 0x0044D4B0, 0x0044D51C, 0x0044D536, 0x0044D564))
FALL_LINES_VA = 0x00487320
FALL_LINE_COUNT = (0x00442A05, *PUSH_BYTE)

DRAWN_LANE_COUNT = 2
OBJECT_EVENT_COUNT = 32
ROAD_EVENT_COUNT = 12


def read_tables(image, loaded):
    return {
        "runway": {
            "runs": read_runs(image),
            "parts": read_parts(image, loaded),
            "pictures": read_pictures(image, loaded),
            "fall_lines": sound_keys(
                loaded, FILES, read_table(image, FALL_LINES_VA, read_code_immediate(image, *FALL_LINE_COUNT))
            ),
        }
    }


def read_ui_strings(image, loaded):
    return {}


def read_runs(image):
    rows = read_rows(image, RUN_TABLE_VA, RUN_COUNT, RUN_COLUMN_COUNT)
    offsets = read_rows(image, OFFSET_TABLE_VA, RUN_COUNT, OFFSET_COLUMN_COUNT, "i")
    return [_run(index, row, offsets[index]) for index, row in enumerate(rows)]


def _run(index, row, offsets):
    steps_per_second, fitting_count, wrong_count, falls, barriers, lane_bits = row
    if steps_per_second <= 0 or min(fitting_count, wrong_count) < 1 or min(falls, barriers) < 0:
        raise DataTableError(f"run {index} has the counts {row}")
    if lane_bits not in OBSTACLE_LANES or bool(OBSTACLE_LANES[lane_bits]) != (falls + barriers > 0):
        raise DataTableError(f"run {index} has the obstacle lanes {lane_bits} for {falls + barriers} obstacles")
    shape_count = fitting_count + wrong_count
    shapes = [offset // PICTURE_STEP for offset in offsets[:shape_count]]
    obstacles = [FALL_PICTURE * PICTURE_STEP] * falls + [BARRIER_PICTURE * PICTURE_STEP] * barriers
    unused = [NO_OFFSET] * (OFFSET_COLUMN_COUNT - shape_count - len(obstacles))
    expected = [shape * PICTURE_STEP for shape in shapes] + unused + obstacles
    if offsets != expected or not set(shapes) <= set(range(SHAPE_COUNT)):
        raise DataTableError(f"run {index} has the offsets {offsets}")
    if len(set(shapes)) != shape_count:
        raise DataTableError(f"run {index} names a shape twice")
    for count, column, picture in ((falls, FALL_COLUMN, FALL_PICTURE), (barriers, BARRIER_COLUMN, BARRIER_PICTURE)):
        if count and offsets[column] != picture * PICTURE_STEP:
            raise DataTableError(f"run {index} has the offset {offsets[column]} in obstacle column {column}")
    return {
        "steps_per_second": steps_per_second,
        "fitting": shapes[:fitting_count],
        "wrong": shapes[fitting_count:],
        "falls": falls,
        "barriers": barriers,
        "obstacle_lanes": list(OBSTACLE_LANES[lane_bits]),
    }


def read_parts(image, loaded):
    last_runs = [read_code_immediate(image, *site) for site in PART_LAST_RUNS]
    runs_per_part = RUN_COUNT // PART_COUNT
    if last_runs != [runs_per_part * part - 1 for part in range(1, PART_COUNT)]:
        raise DataTableError(f"the runway parts end with the runs {last_runs}")
    first_backdrop = _same_at_all_sites(image, "backdrops", FIRST_BACKDROPS)
    first_road = read_code_immediate(image, *FIRST_ROAD)
    first_music = read_code_immediate(image, *FIRST_MUSIC)
    parts = []
    for gap_site, length_site, shift_site in zip(PART_GAPS, PART_LENGTHS, PART_SHIFTS, strict=True):
        shift = read_code_immediate(image, *shift_site)
        parts.append(
            {
                "background": resource_key(loaded, FILES, "ASEQ", first_backdrop + shift),
                "palette": resource_key(loaded, FILES, "RRGB", first_backdrop + shift),
                "road": resource_key(loaded, FILES, "ASEQ", first_road + shift),
                "music": resource_key(loaded, FILES, "WAVE", first_music + shift // 2),
                "gap": read_code_immediate(image, *gap_site),
                "length": read_code_immediate(image, *length_site),
            }
        )
    return parts


def read_pictures(image, loaded):
    first_sheet = _same_at_all_sites(image, "objects", FIRST_PICTURES)
    return [
        {
            "lanes": [
                _picture_lane(loaded, resource_key(loaded, FILES, "ASEQ", first_sheet + picture * PICTURE_STEP + lane))
                for lane in range(DRAWN_LANE_COUNT)
            ]
        }
        for picture in range(PICTURE_COUNT)
    ]


def _picture_lane(loaded, key):
    sheet = sequences.parse(loaded["resources"]["ASEQ"][key])
    events = sheet["tracks"][0]
    if _drawn_events(events) != list(range(1, OBJECT_EVENT_COUNT + 1)):
        raise DataTableError(f"object {key} does not draw events 1 to {OBJECT_EVENT_COUNT}")
    if (events[1]["x"], events[1]["y"]) != (0, 0):
        raise DataTableError(f"object {key} does not begin at its anchor")
    return {"sheet": key, "corner": sheet["anchor"]}


def _drawn_events(events):
    return [index for index, event in enumerate(events) if event["code"] >= 0]


def _same_at_all_sites(image, name, sites):
    values = {read_code_immediate(image, *site) for site in sites}
    if len(values) != 1:
        raise DataTableError(f"the runway {name} start at different numbers {sorted(values)}")
    return values.pop()


def validate(tables, loaded):
    runway = tables["runway"]
    for part in runway["parts"]:
        events = sequences.parse(loaded["resources"]["ASEQ"][part["road"]])["tracks"][0]
        if _drawn_events(events) != list(range(ROAD_EVENT_COUNT)):
            raise DataTableError(f"road {part['road']} does not draw events 0 to {ROAD_EVENT_COUNT - 1}")
    entrance = tables["runway_entrance"]
    objects = [int(row["sequence"].partition(":")[2]) for row in entrance["object_lines"]]
    for index, (run, key) in enumerate(zip(runway["runs"], entrance["compositions"], strict=True)):
        numbers = {row["number"] for row in compositions.parse(loaded["resources"]["COMB"][key])["rows"]}
        shown = [shape for shape, number in enumerate(objects) if number in numbers]
        if shown != sorted(run["fitting"]):
            raise DataTableError(f"the entrance of run {index} shows the shapes {shown}, not {sorted(run['fitting'])}")
