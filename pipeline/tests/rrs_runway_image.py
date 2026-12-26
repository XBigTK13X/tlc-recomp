import struct

from pipeline.games.rrs import entrance_tables, runway_tables
from pipeline.tests.test_rrs_compositions import composition_blob
from pipeline.tests.test_rrs_sequences import sequence_blob

FIRST_BACKDROP = 2700
FIRST_ROAD = 2701
FIRST_MUSIC = 2710
FIRST_ENTRANCE = 2720
FIRST_PICTURE = 2740
FALL_LINES = (2780, 2781)
LEFT_ANCHOR = (0, 90)
MIDDLE_ANCHOR = (70, 95)
FIRST_ROW = (6, 1, 1, 0, 0, -1)
FIRST_OFFSETS = (0, 24, -1, -1, -1, -1, -1, -1)
OTHER_ROW = (8, 2, 1, 2, 1, 5)
OTHER_OFFSETS = (3, 6, 9, -1, -1, 27, 27, 30)
SITE_VALUES = {
    **dict(zip(runway_tables.PART_GAPS, (16, 12, 10), strict=True)),
    **dict(zip(runway_tables.PART_LENGTHS, (15, 20, 25), strict=True)),
    **dict(zip(runway_tables.PART_SHIFTS, (0, 2, 4), strict=True)),
    **dict(zip(runway_tables.PART_LAST_RUNS, (3, 7), strict=True)),
    **dict.fromkeys(runway_tables.FIRST_BACKDROPS, FIRST_BACKDROP),
    **dict.fromkeys(runway_tables.FIRST_PICTURES, FIRST_PICTURE),
    runway_tables.FIRST_ROAD: FIRST_ROAD,
    runway_tables.FIRST_MUSIC: FIRST_MUSIC,
    runway_tables.FALL_LINE_COUNT: len(FALL_LINES),
    entrance_tables.RUNWAY_COMPOSITION: FIRST_ENTRANCE,
}


def runway_writes():
    other_count = runway_tables.RUN_COUNT - 1
    return {
        runway_tables.RUN_TABLE_VA: struct.pack("<6h", *FIRST_ROW) + struct.pack("<6h", *OTHER_ROW) * other_count,
        runway_tables.OFFSET_TABLE_VA: struct.pack("<8i", *FIRST_OFFSETS) + struct.pack("<8i", *OTHER_OFFSETS) * other_count,
        runway_tables.FALL_LINES_VA: struct.pack("<2h", *FALL_LINES),
    }


def add_runway_resources(resources):
    resources["RRGB"] = {f"BEZEL:{FIRST_BACKDROP + shift}": b"" for shift in (0, 2, 4)}
    for shift in (0, 2, 4):
        resources["ASEQ"][f"BEZEL:{FIRST_ROAD + shift}"] = road_sheet(runway_tables.ROAD_EVENT_COUNT)
    for picture in range(runway_tables.PICTURE_COUNT):
        for lane, anchor in enumerate((LEFT_ANCHOR, MIDDLE_ANCHOR)):
            number = FIRST_PICTURE + picture * runway_tables.PICTURE_STEP + lane
            resources["ASEQ"][f"BEZEL:{number}"] = object_sheet(anchor=anchor)
    for run in range(runway_tables.RUN_COUNT):
        resources["COMB"][f"BEZEL:{FIRST_ENTRANCE + run}"] = entrance_picture((0,) if run == 0 else (2, 1))


def road_sheet(event_count):
    return sequence_blob([(0, 0, 0, 0)] * event_count + [(0, 0, -2, 0), (0, 0, -1, 0)])


def object_sheet(event_count=runway_tables.OBJECT_EVENT_COUNT, start=(0, 0), anchor=LEFT_ANCHOR):
    events = [(*start, 0, 0)] + [(0, 0, 0, 0)] * (event_count - 1)
    return sequence_blob([(0, 0, -4, 0), *events, (0, 0, -2, 0), (0, 0, -1, 0)], anchor=bytes([*anchor, 0, 0]))


def entrance_picture(shapes):
    return composition_blob([(entrance_tables.RUNWAY_FIRST_OBJECT + shape, 0, 0, 5, 5, ()) for shape in shapes])
