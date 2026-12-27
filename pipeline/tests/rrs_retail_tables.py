import re

from pipeline.games.rrs import mirror_tables, runway_tables, sequences, table_readers
from pipeline.games.rrs.research import retail_layout

SPEAKING_TABLES = ("world", "room_speech", "runway_entrance", "skillway_entrance", "skillway", "mirror_hall")
RETAIL_RESULT_SOUNDS = (19600, 19601, 19602)
RETAIL_PLAY_ORDER = {
    "world": 4,
    "skillway_entrance": 30,
    "runway_entrance": 12,
    "activity_room": 12,
    "mirror": 14,
    "song": 2,
    "closing": 1,
}


def check_all(tables, loaded):
    check_retail_shell(tables)
    check_retail_entrances(tables)
    check_retail_skillway(tables, loaded)
    check_retail_mirror(tables)
    check_retail_mirror_hall(tables["mirror_hall"])
    check_retail_runway(tables["runway"], loaded)
    check_retail_science(tables["science"])
    check_retail_journal(tables["journal"])
    check_retail_email(tables["email"])
    check_retail_result_sounds(loaded)
    check_retail_boards(tables)


def check_retail_shell(tables):
    assert tables["sign_in"]["player_limit"] == 99
    assert tables["sign_in"]["name_length_limit"] == 15
    assert len(tables["sign_in"]["welcome_back"]["sounds"]) == 5
    order = tables["play_order"]
    assert len(order) == retail_layout.STATE_ORDER_COUNT
    assert [index for index, step in enumerate(order) if "skip" in step] == [3, 29, 55]
    counts = {name: sum(step.get("screen") == name for step in order) for name in RETAIL_PLAY_ORDER}
    assert counts == RETAIL_PLAY_ORDER
    assert [len(tables["movies"][name]) for name in ("songs", "openers")] == [2, 3]
    assert len(tables["transitions"]) == 11


def check_retail_entrances(tables):
    world = tables["world"]
    assert [len(world[name]) for name in ("compositions", "doors", "sam_lines", "visitor_lines")] == [6, 9, 7, 5]
    assert all(re.fullmatch("WORLD:20[34][0-9]|WORLD:212[89]", key) for key in world["sequences_not_started_by_space"])
    speech = tables["room_speech"]["activities"]
    assert [len(row["greetings"]) for row in speech] == [5, 4, 5, 1] * 3
    assert [len(row["reminders"]) for row in speech] == [1, 5, 1, 1] * 3
    assert [len(row["reward_lines"]) for row in speech] == [3] * 12
    runway = tables["runway_entrance"]
    reminders = [len(lines) for place in runway["places"] for stage in place["reminders"] for lines in stage]
    assert reminders == [6, 5, 6, 5, 7, 6, 7, 6, 5, 5, 5, 5]
    skillway = tables["skillway_entrance"]["rooms"]
    assert {len(rule["reminders"]) for room in skillway for rule in room["rules"]} == {9}
    assert all(len(room["rules"]) == 2 for room in skillway)
    steps = [step for name in SPEAKING_TABLES for step in speech_steps_in(tables[name])]
    assert steps
    assert all("lips" in step for step in steps)


def check_retail_skillway(tables, loaded):
    skillway = tables["skillway"]
    assert sorted(place["room"] for place in skillway["places"]) == list(range(30))
    assert [place["levels_up"] for place in skillway["places"]].count(2) == 2
    assert {place["levels_up"] for place in skillway["places"]} == {0, 2}
    assert len({place["music"] for place in skillway["places"]}) == 10
    rooms = skillway["rooms"]
    assert len(rooms) == 30
    counts = [room["tile_count"] for room in rooms]
    assert (min(counts), max(counts)) == (8, 20)
    pictures = [key for key in loaded["resources"]["COMB"] if re.match("SW[0-9]{2}:", key)]
    assert sum(room["picture_count"] for room in rooms) == len(pictures) == 255
    rules = [rule for room in rooms for rule in room["rules"]]
    assert len(rules) == 60
    assert len({rule["tiles"] for rule in rules}) == 59
    assert {len(rule["lines"]) for rule in rules} == {3, 4, 5}
    assert [len(skillway[name]) for name in ("how_to_lines", "praise_lines", "hurt_sounds", "bonus_sheets")] == [11, 5, 8, 5]
    assert [index for index, line in enumerate(skillway["praise_lines"]) if line is None] == [4]


def check_retail_mirror(tables):
    mirror = tables["mirror"]
    levels = mirror["levels"]
    assert len(levels) == 12
    assert {level["left_count"] + level["right_count"] for level in levels} == {6, 12, 18}
    assert [len({level[name] for level in levels}) for name in ("composition", "text", "music")] == [4, 7, 4]
    assert [len(mirror[name]) for name in ("opening_lines", "returning_lines", "idle_lines")] == [12, 12, 2]
    cues = [mirror_tables.cues_in(steps) for steps in mirror["opening_lines"]]
    assert [index for index, names in enumerate(cues) if "demo_starts" in names] == [0, 2, 4, 8]
    assert [cues[index].count("demo_next") for index in (0, 2, 4, 8)] == [2, 2, 3, 3]
    assert [cues[index].count("demo_rests") for index in (0, 2, 4, 8)] == [0, 0, 1, 1]
    for name in ("explain_left", "explain_right"):
        assert {visit: len(lists) for visit, lists in mirror[name].items()} == {"first": 12, "later": 12}
    steps = list(speech_steps_in(mirror))
    assert {step["sound"].partition(":")[0] for step in steps} == {"LLSPCH"}
    assert not any("lips" in step for step in steps)


def check_retail_mirror_hall(hall):
    counts = [len(hall[name]) for name in ("introductions", "reminders", "praise", "door_lines", "sam_lines")]
    assert counts == [12, 2, 5, 2, 2]
    assert hall["music"].startswith("MMIRROR:")


def check_retail_runway(runway, loaded):
    runs = runway["runs"]
    assert [run["steps_per_second"] for run in runs] == [6] * 4 + [8] * 4 + [10] * 4
    assert {len(run["fitting"]) for run in runs} == {1, 2}
    assert {len(run["wrong"]) for run in runs} == {1, 2, 3}
    assert all(not set(run["fitting"]) & set(run["wrong"]) for run in runs)
    assert (runs[0]["falls"], runs[0]["barriers"], runs[0]["obstacle_lanes"]) == (0, 0, [])
    assert {run["falls"] for run in runs[1:]} == {1, 2}
    assert {run["barriers"] for run in runs[1:]} == {1}
    assert all(run["obstacle_lanes"] for run in runs[1:])
    parts = runway["parts"]
    assert [(part["gap"], part["length"]) for part in parts] == [(16, 15), (12, 20), (10, 25)]
    assert all(len({part[name] for part in parts}) == 3 for name in ("background", "palette", "road", "music"))
    resources = loaded["resources"]
    assert all(sequences.is_background(sequences.parse(resources["ASEQ"][part["background"]])) for part in parts)
    assert all(part["palette"] in resources["RRGB"] for part in parts)
    lanes = [picture["lanes"] for picture in runway["pictures"]]
    assert [len(pair) for pair in lanes] == [2] * runway_tables.PICTURE_COUNT
    assert len({lane["sheet"] for pair in lanes for lane in pair}) == 22
    assert {left["corner"][0] for left, _ in lanes} == {0}
    assert all(middle["corner"][0] > 0 for _, middle in lanes)
    assert len(set(runway["fall_lines"])) == 3
    assert {key.partition(":")[0] for key in runway["fall_lines"]} == {"RUNWAYSP"}


def check_retail_science(science):
    levels = science["levels"]
    assert [(level["left_count"], level["right_count"]) for level in levels] == [(2, 1)] * 12
    assert [level["music"] for level in levels] == [f"SCIENCE:{4001 + index // 4}" for index in range(12)]
    played = levels[::2]
    assert [len({level[name] for level in played}) for name in ("composition", "text")] == [6, 6]
    assert [level["text"] for level in levels[1::2]] == [level["text"] for level in played]
    assert {level["composition"] for level in levels[1::2]} == {played[0]["composition"]}
    assert [len(readings) for readings in science["readings"]] == [3] * 12
    assert len({key for readings in science["readings"][::2] for key in readings}) == 18
    for name, clip_count in (("short_lines", 1), ("long_lines", 3)):
        assert len(science[name]) == 12
        steps = [step for lines in science[name] for step in lines]
        assert {step["cue"] for step in steps if "cue" in step} == {"buttons_off", "buttons_on"}
        sounds = [step for step in steps if "sound" in step]
        assert len(sounds) == clip_count * 12
        assert {step["sound"].partition(":")[0] for step in sounds} == {"SCSPCH"}
        assert not any("lips" in step for step in steps)


def check_retail_journal(journal):
    assert journal["levels"] == [
        {
            "composition": f"JOURNAL:{3211 + level}",
            "text": f"JOURNAL:{3201 + level}",
            "section": level + 1,
            "music": f"JOURNAL:{3201 + level}",
        }
        for level in range(3)
    ]
    assert [len(steps) for steps in journal["introductions"]] == [4, 1, 2]
    assert len(journal["return_lines"]) == 1
    assert [[len(steps) for steps in reminders] for reminders in journal["reminders"]] == [[1, 1, 2]] * 3
    first, second, third = journal["reminders"]
    assert first == second
    assert first[0] != third[0]
    assert first[1:] == third[1:]
    spoken = [*journal["introductions"], journal["return_lines"], *first, *second, *third]
    steps = [step for steps in spoken for step in steps]
    assert all(step.keys() == {"sound"} for step in steps)
    region_lines = journal["region_lines"]
    assert [len(lines) for lines in region_lines] == [2, 5, 4, 4, 2, 3]
    region_keys = [key for lines in region_lines for key in lines]
    assert len(set(region_keys)) == 20
    assert {key.partition(":")[0] for key in [*region_keys, *(step["sound"] for step in steps)]} == {"JPICSPCH"}
    assert len(set(journal["region_markers"])) == 6
    assert journal["word_list"] == "JOURNAL:3299"


def check_retail_email(email):
    levels = email["levels"]
    assert [level["composition"] for level in levels] == [f"EMAIL:{3401 + level}" for level in range(3)]
    assert [level["text"] for level in levels] == [f"EMAIL:{3451 + level}" for level in range(3)]
    assert [level["section"] for level in levels] == [1, 2, 3]
    assert {level["music"] for level in levels} == {"EMAIL:3411"}
    assert [level["word_count"] for level in levels] == [6] * 3
    assert [[tray["first_event"] for tray in level["trays"]] for level in levels] == [[2, 2], [8, 2], [8, 8]]
    assert [[level["blank_sides"].count(side) for side in ("left", "right")] for level in levels] == [[3, 3]] * 3
    accepted_counts = [[len(events) for events in level["accepted"]] for level in levels]
    assert accepted_counts == [[1, 3, 1, 1, 2, 3], [1, 2, 4, 1, 1, 3], [5, 4, 4, 1, 3, 2]]
    clips = [[step for step in steps if "sound" in step] for steps in email["introductions"]]
    assert [len(steps) for steps in clips] == [8, 5, 5]
    assert [sum("lips" in step for step in steps) for steps in clips] == [2] * 3
    cues = ["arrive", "gesture_greet", "talk", "gesture_offer", "leave", "sam"]
    assert [[step["cue"] for step in steps if "cue" in step] for steps in email["introductions"]] == [cues] * 3
    assert [len(steps) for steps in email["return_lines"]] == [4, 5, 5]
    counts = [[len(lists) for lists in email[name]] for name in ("idle_lines", "help_lines", "helper_lines")]
    assert counts == [[2] * 3, [4] * 3, [5] * 3]
    assert [sum("lips" in step for step in steps) for steps in email["verdicts"]] == [1, 3]
    assert [step["cue"] for step in email["reminder"] if "cue" in step] == ["sam"]
    assert len(email["reminder"]) == 3
    wrong_lines = email["wrong_lines"]
    wrong_keys = [lines[side] for lines in wrong_lines for side in ("left", "right")]
    assert (len(wrong_keys), len(set(wrong_keys))) == (6, 3)
    assert wrong_lines[0]["right"] == wrong_lines[1]["right"]
    assert all(lines["left"] != lines["right"] for lines in wrong_lines)
    assert len(set(email["incomplete_lines"])) == 2
    assert {key.partition(":")[0] for key in [*wrong_keys, *email["incomplete_lines"]]} == {"EMSPCH"}


def check_retail_result_sounds(loaded):
    for number in RETAIL_RESULT_SOUNDS:
        assert table_readers.resource_key(loaded, mirror_tables.FILES, "WAVE", number).startswith("MMIRROR:")


def speech_steps_in(value):
    if isinstance(value, dict):
        value = [item for name, item in value.items() if name != "closed" and name != "already_finished"]
    if not isinstance(value, list):
        return
    for item in value:
        if isinstance(item, dict) and "sound" in item:
            yield item
        else:
            yield from speech_steps_in(item)


def check_retail_boards(tables):
    assert len(tables["progress"]["compositions"]) == 3
    assert [len(lines) for lines in tables["progress"]["new_rank"]] == [2, 2, 2, 2, 4, 4]
    assert len(tables["bezel"]["activity_counts"]) == len(tables["bezel"]["stage_counts"]) == 13
    assert len(tables["options"]["controls"]) == 13
    assert len(tables["options"]["slides"]["sequences"]) == 17
