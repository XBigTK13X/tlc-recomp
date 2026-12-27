import pytest

from pipeline.games.rrs import (
    board_tables,
    data_tables,
    entrance_tables,
    fingerprint,
    journal_tables,
    mirror_tables,
    science_tables,
    shell_tables,
    skillway_tables,
    table_readers,
)
from pipeline.games.rrs.table_readers import DataTableError
from pipeline.tests import rrs_journal_image, rrs_retail_tables, rrs_science_image
from pipeline.tests import rrs_shell_image as fake
from pipeline.tests.test_rrs_loader import rrs_loaded
from pipeline.tlc.pe_image import PeImage

RETAIL_TABLES = {
    "sign_in",
    "play_order",
    "movies",
    "transitions",
    "world",
    "activity_rooms",
    "room_speech",
    "runway_entrance",
    "skillway_entrance",
    "skillway",
    "mirror",
    "mirror_hall",
    "runway",
    "science",
    "journal",
    "email",
    "progress",
    "bezel",
    "options",
    "quit_question",
    "ui_strings",
}


@pytest.fixture
def loaded():
    return fake.make_loaded()


@pytest.fixture
def dialogs(monkeypatch):
    rows = {
        fake.REMOVE_NAME_DIALOG: fake.dialog_data("Aa", [(1001, "&No"), (1002, "&Yes"), (0xFFFF, "one"), (0xFFFF, "two")]),
        fake.LIST_FULL_DIALOG: fake.dialog_data("Bb", [(1, "OK"), (0xFFFF, "three\rfour")], font=False),
    }
    monkeypatch.setattr(table_readers.pe_resources, "read", lambda image: {table_readers.DIALOG_TYPE: rows})
    return rows


def build(loaded, **changes):
    writes = fake.all_writes()
    writes.update(changes.get("writes", {}))
    image = fake.make_image(writes)
    tables = data_tables.build_tables(image, loaded)
    data_tables.validate_against_resources(tables, loaded)
    return tables


def test_every_shell_table_from_synthetic_data(loaded, dialogs):
    tables = build(loaded)
    assert tables.keys() == RETAIL_TABLES
    assert tables["sign_in"]["welcome_back"] == {"sounds": ["BEZEL:17", "BEZEL:18"]}
    assert tables["play_order"][:5] == [
        {"screen": "world"},
        {"screen": "skillway_entrance"},
        {"screen": "mirror"},
        {"skip": 3},
        {"screen": "runway_entrance"},
    ]
    assert tables["movies"]["songs"] == [{"movie": "tuneone"}, {"movie": "tunetwo"}]
    assert tables["movies"]["openers"] == [{"movie": "logo"}, {"movie": "title"}, {"movie": "start"}]
    assert tables["movies"]["closing"] == {"movie": "end"}
    first_song, second_song = (int(row["sound"].partition(":")[2]) for row in tables["transitions"]["songs"])
    assert second_song - first_song == 13


def test_world_doors(loaded, dialogs):
    doors = build(loaded)["world"]["doors"]
    assert [door["region"] for door in doors] == list(range(1001, 1010))
    assert ["leads_to" in door for door in doors] == [True, True, False] * 3
    stages = [(door["open_from_stage"], door["open_to_stage"]) for door in doors if "leads_to" in door]
    assert stages == [(0, 3)] * 2 + [(4, 7)] * 2 + [(8, 12)] * 2
    assert doors[3]["leads_to"] == {
        "skillway_position": 10,
        "runway": 5,
        "play_order_position": 5,
        "mirror": 4,
        "activity": 4,
    }
    assert set(doors[2]["closed"]) == {"sound", "later"}
    assert set(doors[8]["closed"]) == {"sequence"}


def test_entrances(loaded, dialogs):
    tables = build(loaded)
    entrance = tables["runway_entrance"]
    greeting_sounds = [[lines[1]["sound"] for lines in place["greetings"]] for place in entrance["places"]]
    assert greeting_sounds == [["BEZEL:31", "BEZEL:32"], ["BEZEL:33", "BEZEL:34"], ["BEZEL:35", "BEZEL:36"]]
    assert entrance["places"][1]["instructions"][1][0][1] == {"sound": "BEZEL:47"}
    assert entrance["object_lines"][0]["sequence"] == "BEZEL:21051"
    rooms = tables["skillway_entrance"]["rooms"]
    assert [rule["introduction"][0] for rule in rooms[0]["rules"]] == [{"cue": "first_host"}, {"cue": "second_host"}]
    assert rooms[29]["rules"][1]["introduction"][1:3] == [{"sound": "BEZEL:11", "lips": "BEZEL:11"}, {"pause": 8}]


def test_activity_rooms(loaded, dialogs):
    tables = build(loaded)
    rooms = tables["activity_rooms"]
    assert [room["composition"] for room in rooms["tower"]] == ["BEZEL:100", "BEZEL:101", "BEZEL:102"]
    kinds = [room["kind"] for room in rooms["activities"]]
    assert kinds == ["science", "journal", "science", "email"] * 3
    assert rooms["activities"][0]["finished"] == {"composition": "BEZEL:104"}
    speech = tables["room_speech"]
    assert ["unfinished_lines" in row for row in speech["activities"]] == [kind != "science" for kind in kinds]
    assert len(speech["already_finished"]["sounds"]) == 3


def test_boards(loaded, dialogs):
    tables = build(loaded)
    assert tables["progress"]["rank_limits"] == [10, 20, 30, 40, 50, 60]
    assert "saved_field" not in tables["progress"]["lines"]["points_heading"]
    assert tables["bezel"]["control_rows"]["stages_reached"] == list(range(18, 31))
    actions = [control["action"] for control in tables["options"]["controls"]]
    assert actions == list(board_tables.OPTIONS_ACTIONS.values())
    assert tables["options"]["controls"][0]["sequence"] == f"BEZEL:{fake.FIRST_CONTROL + 1}"
    assert tables["options"]["slides"]["sequences"] == [f"BEZEL:{fake.FIRST_SLIDE + index}" for index in range(3)]


def test_skillway(loaded, dialogs):
    skillway = build(loaded)["skillway"]
    assert skillway["places"][2] == {
        "room": 27,
        "start_composition": f"SW28:{fake.SKILLWAY_START}",
        "faces_left": True,
        "levels_up": 2,
        "music": "BEZEL:202",
    }
    assert [(place["faces_left"], place["levels_up"]) for place in skillway["places"][:2]] == [(False, 0), (True, 0)]
    room = skillway["rooms"][29]
    assert (room["skill"], room["picture_count"], room["tile_count"]) == (3, 2, 8)
    assert [rule["tiles"] for rule in room["rules"]] == [f"BEZEL:{sheet}" for sheet in fake.SKILLWAY_TILE_SHEETS]
    assert [len(rule["lines"]) for rule in room["rules"]] == [3, 4]
    assert room["rules"][0]["lines"][0] == [{"sound": "BEZEL:11", "lips": "BEZEL:11"}]
    assert skillway["how_to_lines"][10] == [{"sound": "BEZEL:41"}]
    assert skillway["praise_lines"][3:] == [[{"sound": "BEZEL:54"}], None]
    assert skillway["hurt_sounds"] == [f"BEZEL:{number}" for number in range(61, 69)]
    numbers = [int(key.partition(":")[2]) for key in skillway["bonus_sheets"]]
    assert [number - numbers[0] for number in numbers] == [0, 2, 4, 6, 8]


@pytest.mark.parametrize(
    "kind, key, blob, message",
    [
        ("COMB", "SW01:30003", fake.composition_blob([(-5, 0, 0, 5, 5, ())]), "3 pictures instead of 2"),
        ("COMB", "SW01:30002", fake.composition_blob([(-104, 0, 0, 5, 5, ())]), "tile slots once"),
        ("COMB", "BEZEL:30001", b"", "starts in BEZEL:30001"),
        ("ASEQ", "BEZEL:2500", fake.tile_sheet(19), "does not hold 20 tiles"),
    ],
)
def test_skillway_rejects_resources(loaded, dialogs, kind, key, blob, message):
    loaded["resources"][kind][key] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


def test_skillway_validation_finds_missing_keys(loaded, dialogs):
    tables = build(loaded)
    for kind, key in (
        ("COMB", tables["skillway"]["places"][0]["start_composition"]),
        ("WAVE", tables["skillway"]["hurt_sounds"][0]),
        ("ASEQ", tables["skillway"]["bonus_sheets"][0]),
        ("ASEQ", tables["skillway"]["rooms"][0]["rules"][1]["tiles"]),
    ):
        blob = loaded["resources"][kind].pop(key)
        with pytest.raises(DataTableError, match=f"1 skillway {kind} missing"):
            skillway_tables.validate(tables, loaded)
        loaded["resources"][kind][key] = blob


def test_mirror(loaded, dialogs):
    mirror = build(loaded)["mirror"]
    assert mirror["levels"][11] == {
        "composition": f"BEZEL:{fake.MIRROR_COMPOSITION}",
        "left_count": fake.MIRROR_LEFT_COUNT,
        "right_count": fake.MIRROR_RIGHT_COUNT,
        "text": f"BEZEL:{fake.MIRROR_TEXT}",
        "music": "BEZEL:211",
    }
    assert mirror["opening_lines"][0][:3] == [{"cue": "host"}, {"cue": "demo_starts"}, {"sound": "BEZEL:71"}]
    assert mirror["opening_lines"][1] == mirror["returning_lines"][0] == [{"cue": "host"}, {"sound": "BEZEL:76"}]
    assert [len(steps) for steps in mirror["idle_lines"]] == [2, 3]
    assert mirror["explain_left"]["later"][5] == [{"cue": "sam"}, {"cue": "explain_left"}, {"sound": "BEZEL:82"}]
    assert mirror["explain_right"]["first"][5][1:3] == [{"sound": "BEZEL:81"}, {"cue": "explain_right"}]
    assert mirror["explanation_waits"] == [{"cue": "host"}, {"sound": "BEZEL:79"}]


def test_mirror_hall(loaded, dialogs):
    hall = build(loaded)["mirror_hall"]
    counts = [len(hall[name]) for name in ("introductions", "reminders", "praise", "door_lines", "sam_lines")]
    assert counts == [12, 2, 3, 2, 1]
    assert hall["praise"][0] == [
        {"cue": "visitor"},
        {"sound": "BEZEL:11", "lips": "BEZEL:11"},
        {"cue": "visitor_leaves"},
    ]
    assert hall["sam_lines"][0][0] == {"cue": "sam"}
    assert hall["music"] == f"BEZEL:{fake.MIRROR_HALL_MUSIC}"


@pytest.mark.parametrize(
    "kind, number, blob, message",
    [
        ("TEXT", fake.MIRROR_TEXT, fake.mirror_text(5), "does not number its sections"),
        ("TEXT", fake.MIRROR_TEXT, fake.text_blob("aa"), "a text without sections"),
        ("TEXT", fake.MIRROR_TEXT, fake.text_blob(*[f"&{ii},0" for ii in range(1, 7)], "&"), "not one text block"),
        ("ASEQ", fake.MIRROR_DEMO, fake.demonstration_sheet(4), "for 4 pictures"),
    ],
)
def test_mirror_rejects_resources(loaded, dialogs, kind, number, blob, message):
    loaded["resources"][kind][f"BEZEL:{number}"] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


def test_science(loaded, dialogs):
    science = build(loaded)["science"]
    assert science["levels"][11] == {
        "composition": f"BEZEL:{rrs_science_image.COMPOSITION}",
        "left_count": 2,
        "right_count": 1,
        "text": f"BEZEL:{rrs_science_image.TEXT}",
        "music": "BEZEL:2812",
    }
    assert [level["music"] for level in science["levels"][3:5]] == ["BEZEL:2810", "BEZEL:2811"]
    assert science["short_lines"] == [[{"cue": "buttons_off"}, {"sound": "BEZEL:2820"}, {"cue": "buttons_on"}]] * 12
    assert [step["sound"] for step in science["long_lines"][7][1::2]] == ["BEZEL:2821", "BEZEL:2822", "BEZEL:2823"]
    assert science["readings"] == [["BEZEL:2830", "BEZEL:2831", "BEZEL:2832"]] * 12


@pytest.mark.parametrize(
    "kind, number, blob, message",
    [
        ("TEXT", rrs_science_image.TEXT, rrs_science_image.passages(2), "science level 0 does not number"),
        ("TEXT", rrs_science_image.TEXT, rrs_science_image.passages(line="aa"), "without an underlined run"),
        ("ASEQ", rrs_science_image.PICTURE, rrs_science_image.picture_sheet(2), "one cel for each of its 3 sections"),
        ("COMB", rrs_science_image.COMPOSITION, rrs_science_image.board((4010, 4011, -4010)), "the click rectangles"),
        (
            "COMB",
            rrs_science_image.COMPOSITION,
            rrs_science_image.board(rrs_science_image.BOARD_NUMBERS[:-1]),
            "has 0 rows of region 1",
        ),
    ],
)
def test_science_rejects_resources(loaded, dialogs, kind, number, blob, message):
    loaded["resources"][kind][f"BEZEL:{number}"] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


def test_journal(loaded, dialogs):
    journal = build(loaded)["journal"]
    assert journal["levels"][2] == {"composition": "BEZEL:2902", "text": "BEZEL:2912", "section": 3, "music": "BEZEL:2922"}
    assert journal["introductions"] == [
        [{"sound": "BEZEL:2950"}, {"sound": "BEZEL:2951"}],
        [{"sound": "BEZEL:2952"}],
        [{"sound": "BEZEL:2953"}],
    ]
    assert journal["return_lines"] == [{"sound": "BEZEL:2954"}]
    reminders = [[step["sound"] for steps in level for step in steps] for level in journal["reminders"]]
    assert reminders == [[f"BEZEL:{number}", "BEZEL:2961", "BEZEL:2962"] for number in (2963, 2964, 2965)]
    assert journal["region_lines"][5] == ["BEZEL:2980", "BEZEL:2981"]
    assert journal["region_markers"] == [f"BEZEL:{number}" for number in range(2940, 2946)]
    assert journal["word_list"] == "BEZEL:2930"


@pytest.mark.parametrize(
    "kind, number, blob, message",
    [
        ("COMB", 2901, rrs_journal_image.board(1, dropped=(3228,)), "level 1 has 0 rows of 3228"),
        ("COMB", 2901, rrs_journal_image.board(1, added=(3223,)), "level 1 has 2 rows of 3223"),
        ("COMB", 2901, rrs_journal_image.board(1, dropped=(2943,)), "level 1 has 0 rows of 2943"),
        ("COMB", 2901, rrs_journal_image.board(1, added=(-1,)), "level 1 has the regions"),
        ("TEXT", 2911, rrs_journal_image.page(1), "level 1 has 0 sections 2"),
        ("TEXT", 2911, rrs_journal_image.page(2, typing_area=False), "level 1 has the text commands"),
        ("ASEQ", 2944, rrs_journal_image.marker_sheet(2), "has 2 cels instead of one"),
        ("TEXT", 2930, rrs_journal_image.word_list(phrases=()), "opens with 0 phrases"),
        ("TEXT", 2930, rrs_journal_image.word_list(word_count=5), "has only 7 entries"),
        ("TEXT", 2930, rrs_journal_image.page(1), "not a list of lines"),
    ],
)
def test_journal_rejects_resources(loaded, dialogs, kind, number, blob, message):
    loaded["resources"][kind][f"BEZEL:{number}"] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


def test_ui_strings(loaded, dialogs):
    strings = build(loaded)["ui_strings"]
    assert strings["remove_name_question"] == "one two"
    assert (strings["remove_name_no"], strings["remove_name_yes"]) == ("No", "Yes")
    assert (strings["list_full_title"], strings["list_full_message"]) == ("Bb", "three\nfour")
    assert strings["rank_5"] == "ff"
    assert strings["progress_points_earned"] == "%d of %d"


@pytest.mark.parametrize(
    "writes, message",
    [
        ({0x0043D98C: bytes(5)}, "unexpected instruction"),
        ({shell_tables.PLAY_ORDER_VA: fake.longs(6, 5, 3, 6, 0)}, "holds state 5"),
        ({shell_tables.PLAY_ORDER_VA: fake.longs(6, -3, 3, 6, 0)}, "skips past the end"),
        ({shell_tables.PLAY_ORDER_VA: fake.longs(6, 9, 0)}, "does not end with"),
        ({entrance_tables.WORLD_DOOR_VA: fake.words(0, 1, 1, 0, 3)}, "leads to activity 3"),
        ({entrance_tables.WORLD_DOOR_VA: fake.words(30, 1, 1, 0, 0)}, "skillway_position 30"),
        ({entrance_tables.WORLD_FIRST_VISIT_VA: fake.words(-109, 0)}, "code -109"),
        ({entrance_tables.WORLD_FIRST_VISIT_VA: fake.words(0)}, "is empty"),
        ({entrance_tables.WORLD_FIRST_VISIT_VA: fake.words(30001, 0)}, "WAVE 30001 is in none"),
        ({entrance_tables.SKILLWAY_ORDER_VA: fake.words(1)}, "every room once"),
        ({skillway_tables.PLACE_TABLE_VA + 8: fake.words(5)}, "in a different order"),
        ({skillway_tables.PLACE_TABLE_VA + 4: fake.words(0x80)}, "place 0 has the flags 0x80"),
        ({skillway_tables.HURT_COUNTS[0][0]: b"\x6a\x07"}, "different counts of sounds"),
        ({skillway_tables.RULE_LINE_VAS[0] + 4: fake.longs(skillway_tables.PRAISE_LINES_VA)}, "silent rule line"),
        ({entrance_tables.ROOM_SAM_AFTER_COUNT_VA: fake.longs(0)}, "count of 0"),
        ({mirror_tables.IDLE_LINES_VA + 4: fake.longs(mirror_tables.HALL_REMINDERS_VA)}, "idle lines differ"),
        ({mirror_tables.EXPLANATION_WAITS_VA + 44: fake.longs(0)}, "has 11 levels instead of 12"),
        ({mirror_tables.RETURNING_LINES_VA + 4: fake.longs(fake.MIRROR_HEAP_VA)}, "holds a demonstration cue"),
        ({fake.MIRROR_HEAP_VA + 2: fake.words(-143)}, "level 0 has the demonstration cues"),
        ({mirror_tables.EXPLANATION_VAS["explain_left"]["first"] + 4: fake.longs(fake.MIRROR_HEAP_VA)}, "its own picture"),
        ({mirror_tables.HALL_CHOICES["sam_lines"][0]: fake.longs(fake.MIRROR_HEAP_VA)}, "code -140"),
        ({mirror_tables.HALL_CHOICES["door_lines"][0] + 4: fake.longs(fake.HEAP_VA)}, "hall door_lines has the cues"),
        ({mirror_tables.HALL_MUSIC[0]: bytes(5)}, "unexpected instruction"),
        ({fake.SCIENCE_HEAP_VA + 2: fake.words(-122)}, "level 0 has the short_lines"),
        ({fake.SCIENCE_HEAP_VA: fake.words(-130)}, "code -130"),
        ({science_tables.LEVEL_TABLE_VA + 8: fake.longs(2)}, "WAVE -500 is in none"),
        ({science_tables.READINGS_VA + 4: fake.longs(fake.SCIENCE_HEAP_VA + 2)}, "WAVE -122 is in none"),
        ({science_tables.MUSIC_SHIFT[0]: bytes(3)}, "unexpected instruction"),
        ({fake.JOURNAL_HEAP_VA: fake.words(-5)}, "holds more than clips"),
        ({fake.JOURNAL_HEAP_VA: fake.words(-110)}, "code -110"),
        ({journal_tables.REMINDER_COUNT_VA: fake.longs(4)}, "has 4 reminders"),
        ({journal_tables.FIRST_MUSIC[0]: bytes(5)}, "unexpected instruction"),
        ({board_tables.OPTIONS_CASE_ADDRESSES_VA + 4: fake.longs(0x401000)}, "options case 1 leads"),
        ({board_tables.OPTIONS_CONTROL_CASES_VA: bytes([0, 0])}, "options board has the actions"),
        ({board_tables.OPTIONS_CONTROL_CASES_VA: bytes([99])}, "uses case 99"),
    ],
)
def test_rejects(loaded, dialogs, writes, message):
    with pytest.raises(DataTableError, match=message):
        build(loaded, writes=writes)


def test_rejects_missing_dialogs_and_strings(loaded, dialogs):
    dialogs[fake.LIST_FULL_DIALOG] = fake.dialog_data("Bb", [(0xFFFF, "three")])
    with pytest.raises(DataTableError, match="has no buttons"):
        build(loaded)
    del dialogs[fake.LIST_FULL_DIALOG]
    with pytest.raises(DataTableError, match="is missing"):
        build(loaded)


def test_retail_tables(rrs_loaded):
    tables = data_tables.extract(rrs_loaded["file_bytes"][fingerprint.EXECUTABLE], rrs_loaded)
    assert tables.keys() == RETAIL_TABLES
    rrs_retail_tables.check_all(tables, rrs_loaded)
    assert len(tables["ui_strings"]) == 17
    assert [tables["ui_strings"][name].count("%d") for name in ("progress_points_earned", "rank_0")] == [2, 0]
