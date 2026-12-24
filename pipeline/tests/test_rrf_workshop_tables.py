import copy
import itertools

import pytest

from pipeline.games.rrf import (
    animal_map_tables,
    animal_riddles_tables,
    animations,
    board_measure_tables,
    clip_tables,
    entries,
    sounds,
    table_readers,
    texts,
    workshop_tables,
)
from pipeline.games.rrf.table_readers import DataTableError
from pipeline.tests.rrf_workshop_image import DRAWS, PUSH_STEPS, THROW, UNITS, riddle_text
from pipeline.tests.test_rrf_data_tables import image, resource_index, retail_resources, retail_tables, tables
from pipeline.tests.test_rrf_store_tables import assert_lines_fit
from pipeline.tests.test_rrf_treehouse_tables import assert_fits, pose_count_of, track_of

WORKSHOP_CHARACTERS = {"babs": "3902", "rabbit": "3903"}
MAP_CHARACTERS = {"singer": "3018", "rabbit": "3019", "babs": "3020"}
RIDDLE_CHARACTER = "3514"
BOARD_CHARACTERS = {"babs": "3128", "rabbit": "3129"}
RABBIT_GESTURES = ("rabbit_out", "rabbit_behind", "push")
PROJECT_SHEETS = ("3108", "3111", "3114", "3117")
MISSING_ANIMAL = 26
CLUE_COUNT = 24
UNUSED_CLUE = 17
SCREEN_WIDTH = 640
END_CEL = 30
MIDDLE_CEL = 15
LONG_END_CEL = 35


def change_arrival(tables):
    tables["workshop"]["arrivals"][0].pop(0)


def change_beside(tables):
    tables["workshop"]["first_visit"][3]["beside"] = True


def change_habitat_count(tables):
    tables["animal_map"]["habitat_count"] = 4


def change_single_set(tables):
    tables["animal_map"]["single_set_habitat"] = 5


def change_music(tables):
    tables["animal_map"]["music"]["choices"].pop(0)


def change_answer(tables):
    tables["animal_map"]["wrong"][0] = tables["animal_map"]["right"][0]


def change_both(tables):
    riddle = tables["animal_riddles"]["levels"][0][0]
    riddle["wrong"][1] = riddle["right"][0]


def change_few(tables):
    tables["animal_riddles"]["levels"][0][0]["right"][0] = animal_riddles_tables.NO_ANIMAL


def change_animal(tables):
    tables["animal_riddles"]["levels"][0][0]["right"][0] = 30


def change_clues(tables):
    tables["animal_riddles"]["levels"][0][0]["clues"] = []


def change_units(tables):
    tables["board_measure"]["units"].reverse()


def change_draw(tables):
    tables["board_measure"]["draws"][0][0][0] = 2


def change_height(tables):
    tables["board_measure"]["draws"][0][0][1] = 2


def change_amounts(tables):
    del tables["board_measure"]["amounts"][4:]


def change_push(tables):
    tables["board_measure"]["push_steps"] = [0] * 11


@pytest.mark.parametrize(
    "change, message",
    [
        (change_arrival, "workshop arrival starts with babs"),
        (change_beside, "workshop visit needs 0 lines"),
        (change_habitat_count, "4 habitats"),
        (change_single_set, "does not exist"),
        (change_music, "usual music"),
        (change_answer, "share clips"),
        (change_both, "both right and wrong"),
        (change_few, "do not fill the board"),
        (change_animal, "has no picture"),
        (change_clues, "has the clues"),
        (change_units, "blocks are"),
        (change_draw, "three different boards"),
        (change_height, "too high"),
        (change_amounts, "cannot be said"),
        (change_push, "never pushed"),
    ],
)
def test_validate_rejects(tables, resource_index, change, message):
    changed = copy.deepcopy(tables)
    change(changed)
    with pytest.raises(DataTableError, match=message):
        workshop_tables.validate(changed, resource_index)


def test_workshop(tables):
    workshop = tables["workshop"]
    assert [len(speech) for speech in workshop["arrivals"]] == [3] * 3
    assert len({speech[0]["clip"] for speech in (*workshop["arrivals"], workshop["arrivals_done"])}) == 1
    assert [choice[0][0]["speaker"] for choice in workshop["idle"]] == ["babs", "rabbit"]
    assert workshop["entries"].keys() == {"animal_riddles", "board_measure"}


def test_animal_map(tables):
    table = tables["animal_map"]
    assert (table["habitat_count"], table["single_set_habitat"], table["solved_for_class_two"]) == (5, 1, 4)
    assert [len(table[name]) for name in animal_map_tables.CLIP_LISTS] == [4, 3, 2, 5, 10]
    first, second = table["greetings"]
    assert first[0] == second[0] == table["first_visit"][0]
    assert int(second[1]["clip"]) == int(first[1]["clip"]) + 1
    assert [[line["speaker"] for line in speech] for speech in table["farewell"]] == [["babs", "rabbit"]] * 3
    assert table["music"]["usual"] == table["music"]["choices"][0]


def test_unknown_speaker_of_a_run_fails(image):
    address = animal_map_tables.GREETINGS[0] - clip_tables.RUN_SPEAKER_DISTANCE
    image.write_immediate((address, *clip_tables.PUSH_GLOBAL), 0x00440000)
    with pytest.raises(DataTableError, match="unknown speaker"):
        animal_map_tables.read_table(image, {})


def test_animal_riddles(tables):
    table = tables["animal_riddles"]
    assert [riddle["clues"] for riddles in table["levels"] for riddle in riddles] == [[0], [0], [0, 2]]
    riddle = table["levels"][1][0]
    assert riddle["text"] == "text 2"
    assert riddle["right"] == [1, 2, -1, 3, 4, -1, -1, -1, -1, -1]
    assert riddle["wrong"] == [5, -1, 6, 7, -1, -1]
    assert list(itertools.chain(*table["line_throw"])) == THROW
    assert list(itertools.chain(*table["log_throw"])) == THROW[::-1]
    assert table["voice_clips"] == table["first_visit"][1::2]


def test_missing_riddle_level_fails(image, resource_index):
    resource_index[entries.TEXT][str(texts.RIDDLE_IDS[0])] = riddle_text((1, 2))
    with pytest.raises(DataTableError, match="levels"):
        animal_riddles_tables.read_table(image, resource_index)


def test_board_measure(tables):
    table = tables["board_measure"]
    assert (table["units"], table["push_steps"]) == (UNITS, PUSH_STEPS)
    assert table["draws"] == [[list(draw) for draw in level] for level in DRAWS]
    first_opener = int(table["openers"][0])
    assert [int(clip) - first_opener for clip in table["openers"]] == [0, 2, 4, 6, 8]
    assert [int(clip) - first_opener for clip in table["closers"]] == [1, 3, 5, 7, 9]
    assert [line["speaker"] for line in table["first_visit"]] == ["babs", "rabbit", "babs", "babs"]
    gestures = table["gestures"]
    for name in ("rabbit_behind", "push"):
        others, last = gestures[name][:3], gestures[name][3]
        assert len(set(others)) == 1 and int(last) == int(others[0]) + 1


@pytest.mark.parametrize(
    "row, message",
    [
        ((board_measure_tables.DRAW_VAS[1][1][2], *table_readers.PUSH_BYTE), "three numbers"),
        (board_measure_tables.LEVEL_THREE_FIRST_OPENER, "level 3 openers"),
        (board_measure_tables.LAST_PUSH_PROJECT, "expected 3"),
        (board_measure_tables.PUSH_STEP_COUNT_ROW, "expected 11"),
    ],
)
def test_board_measure_mismatch_fails(image, row, message):
    image.write_immediate(row, 1)
    with pytest.raises(DataTableError, match=message):
        board_measure_tables.read_table(image, {})


def test_retail_workshop(retail_tables, track_of, pose_count_of):
    workshop = retail_tables["workshop"]
    speeches = clip_tables.inside_speeches(workshop)
    assert not any("beside" in line for speech in speeches for line in speech)
    assert len(workshop["first_visit"]) == 12
    assert [len(speech) for speech in workshop["arrivals"]] == [3] * 3
    assert [len(speech) for speech in workshop["returns"]] == [2] * 3
    assert [len(workshop[name]) for name in ("arrivals_done", "returns_done", "farewell")] == [5, 2, 2]
    hints = {speaker: [len(speech) for speech in variants] for speaker, variants in workshop["hints"].items()}
    assert hints == {"babs": [1], "rabbit": [1]}
    assert [[len(speech) for speech in choice] for choice in workshop["idle"]] == [[1], [1]]
    assert [len(speech) for speech in workshop["entries"].values()] == [1, 1]
    assert workshop["entries"]["animal_riddles"] == workshop["entries"]["board_measure"]
    way_in = workshop["first_visit"][0]
    assert way_in["speaker"] == "rabbit"
    assert all(speech[0] == way_in for speech in (*workshop["arrivals"], workshop["arrivals_done"]))
    assert_lines_fit(speeches, WORKSHOP_CHARACTERS, track_of, pose_count_of)


def test_retail_animal_map(retail_tables, track_of, pose_count_of):
    table = retail_tables["animal_map"]
    assert len(table["first_visit"]) == 6
    assert [[len(speech) for speech in table[name]] for name in ("greetings", "idle", "farewell")] == [
        [2] * 2,
        [1] * 2,
        [2] * 6,
    ]
    assert [len(table[name]) for name in animal_map_tables.CLIP_LISTS] == [7, 4, 3, 5, 10]
    assert table["hints"].keys() == {"babs", "rabbit", "singer"}
    assert len({speech[0]["clip"] for speech in table["greetings"]}) == 1
    assert table["idle"] == [table["hints"][speaker][0] for speaker in ("babs", "rabbit")]
    assert len(set(table["music"]["choices"])) == 4 and table["music"]["usual"] == table["music"]["choices"][0]
    assert (table["habitat_count"], table["solved_for_class_two"]) == (5, 2)
    speeches = animal_map_tables.speeches_of(table)
    speeches.append([{"speaker": "babs", "clip": clip} for name in animal_map_tables.CLIP_LISTS for clip in table[name]])
    assert_lines_fit(speeches, MAP_CHARACTERS, track_of, pose_count_of)


def assert_spoken_with_tracks(clips, resource_index):
    for clip in clips:
        assert sounds.decode_speech(resource_index[entries.SPEECH][clip]).track is not None


def test_retail_animal_riddles(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["animal_riddles"]
    assert [len(riddles) for riddles in table["levels"]] == [7, 16, 20]
    assert [{len(riddle["clues"]) for riddle in riddles} for riddles in table["levels"]] == [{1}, {1}, {2}]
    riddles = animal_riddles_tables.riddles_of(table)
    assert {clue for riddle in riddles for clue in riddle["clues"]} == set(range(CLUE_COUNT)) - {UNUSED_CLUE}
    for riddle in riddles:
        assert (len(riddle["right"]), len(riddle["wrong"])) == (10, 6)
        assert MISSING_ANIMAL not in riddle["right"] + riddle["wrong"]
        assert riddle["text"] and not set(riddle["text"]) & set(",\r\n")
    assert [len(table[name]) for name in ("line_throw", "log_throw")] == [5, 5]
    assert [sum(axis) for axis in zip(*table["line_throw"], strict=True)] == [42, -72]
    assert [len(table[name]) for name in animal_riddles_tables.CLIP_LISTS] == [4, 2, 2, 5, 3, 3, 2, 3]
    _, resource_index = retail_resources
    gestures = set(table["gestures"].values())
    assert len(gestures) == 3 and gestures <= resource_index[entries.TRACK].keys()
    clue_clips = table_readers.key_run(table["clue_base"], CLUE_COUNT)
    assert_spoken_with_tracks({*animal_riddles_tables.clips_of(table), *clue_clips} - gestures, resource_index)
    for gesture in gestures:
        assert_fits(track_of(gesture), pose_count_of(RIDDLE_CHARACTER))


def test_retail_board_measure(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["board_measure"]
    assert (len(table["units"]), len(table["push_steps"])) == (3, 11)
    assert [[len(draw) for draw in draws] for draws in table["draws"]] == [[2] * 3] * 3
    for _, _, length in board_measure_tables.boards_of(table):
        last_cel = LONG_END_CEL if (length - END_CEL - LONG_END_CEL) % MIDDLE_CEL == 0 else END_CEL
        middle = length - END_CEL - last_cel
        assert length >= 60 and middle >= 0 and middle % MIDDLE_CEL == 0
    assert [len(table[name]) for name in board_measure_tables.CLIP_LISTS] == [5, 6, 6, 9, 3, 3, 4, 4, 4, 4]
    assert [len(group) for group in (*table["tips"], *table["unit_names"])] == [2] * 6
    assert [len(table["wrong"][name]) for name in ("openers", "too_long", "too_short", "ends")] == [3, 3, 3, 2]
    _, resource_index = retail_resources
    gestures = board_measure_tables.keys_within(table["gestures"])
    assert len(gestures) == 10 and gestures <= resource_index[entries.TRACK].keys()
    assert_spoken_with_tracks(board_measure_tables.clips_of(table) - gestures, resource_index)
    assert_lines_fit([table["first_visit"]], BOARD_CHARACTERS, track_of, pose_count_of)
    for name, keys in table["gestures"].items():
        speaker = "rabbit" if name in RABBIT_GESTURES else "babs"
        for key in [keys] if isinstance(keys, str) else keys:
            assert_fits(track_of(key), pose_count_of(BOARD_CHARACTERS[speaker]))


def test_retail_project_is_pushed_off_the_screen(retail_tables, retail_resources):
    steps = itertools.cycle(retail_tables["board_measure"]["push_steps"])
    distance = sum(itertools.islice(steps, 42))
    _, resource_index = retail_resources
    for sheet in PROJECT_SHEETS:
        project = animations.decode_animation(resource_index[entries.ANIMATION][sheet])
        left = min(placement.x for placement in project.frames[4].placements)
        assert left + distance >= SCREEN_WIDTH
