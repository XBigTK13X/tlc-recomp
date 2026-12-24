import copy
import itertools

import pytest

from pipeline.games.rrf import (
    animations,
    clip_tables,
    entries,
    feelings_tables,
    missing_notes_tables,
    picture_painting_tables,
    studio_tables,
    texts,
)
from pipeline.games.rrf.table_readers import DataTableError
from pipeline.tests.rrf_studio_image import CLASSES, PAINT_OFFSETS, PHRASES, SILENT_OPENING, melody_text
from pipeline.tests.test_rrf_data_tables import image, resource_index, retail_resources, retail_tables, tables
from pipeline.tests.test_rrf_store_tables import assert_lines_fit
from pipeline.tests.test_rrf_treehouse_tables import assert_fits, pose_count_of, track_of
from pipeline.tests.test_rrf_workshop_tables import assert_spoken_with_tracks

STUDIO_CHARACTERS = {"pierre": "4902", "rabbit": "4903"}
FEELINGS_CHARACTERS = {"pierre": "4022", "rabbit": "4023", "singer": "4024"}
MAT_CHARACTER = "4509"
PIERRE_CHARACTER = "4510"
MAT_LISTS = ("round_remarks", "note_gestures", "help", "idle")
PIERRE_LISTS = (
    "greetings",
    "tune_openings",
    "phrase_openings",
    "wrong",
    "praise",
    "round_answers",
    "round_gestures",
)
PAINTER_CHARACTER = "4117"
PAINTING_SHEETS = {
    11: ("4103", "4115"),
    8: ("4106", "4107"),
    4: ("4104", "4105", "4112"),
    2: ("4114", "4113", "4109", "4108", "4110", "4111"),
}
BRUSH_TIP_SHEET = "4116"
NOTE_SHEETS = ("4502", "4503", "4504")


def change_beside(tables):
    del tables["studio"]["first_visit"][5]["beside"]


def change_arrival(tables):
    tables["studio"]["arrivals"][0].pop(0)


def change_idle(tables):
    tables["studio"]["idle"][0].pop(0)


def change_feelings(tables):
    tables["feelings"]["classes"][0][0] = 1


def change_class_size(tables):
    first, second = tables["feelings"]["classes"]
    first.append(second.pop())


def change_answer(tables):
    tables["feelings"]["wrong_names"] = tables["feelings"]["names"][0]


def change_song(tables):
    tunes = tables["missing_notes"]["tunes"]
    tunes[0]["song"] = tunes[1]["song"]


def change_note(tables):
    tables["missing_notes"]["tunes"][3]["phrases"][2][0] = 8


def change_note_sounds(tables):
    tables["missing_notes"]["wrong_sounds"].pop()


def change_held_back(tables):
    tables["missing_notes"]["held_back_opening"] = 3


def change_hand_full(tables):
    tables["picture_painting"]["hand_full"].reverse()


def change_remark(tables):
    table = tables["picture_painting"]
    table["remarks"][0] = table["greetings"][0]


def change_effect(tables):
    table = tables["picture_painting"]
    table["fill_sound"] = table["slot_sound"]


@pytest.mark.parametrize(
    "change, message",
    [
        (change_beside, "studio visit needs 1 lines"),
        (change_arrival, "studio arrival starts with pierre"),
        (change_idle, "not his hint"),
        (change_feelings, "every feeling once"),
        (change_class_size, "does not fill 3 figures"),
        (change_answer, "share clips"),
        (change_song, "share a song"),
        (change_note, "does not fit 8 keys"),
        (change_note_sounds, "wrong_sounds has 7"),
        (change_held_back, "held back opening 3"),
        (change_hand_full, "last idle lines"),
        (change_remark, "voices of the painting"),
        (change_effect, "effects of the painting"),
    ],
)
def test_validate_rejects(tables, resource_index, change, message):
    changed = copy.deepcopy(tables)
    change(changed)
    with pytest.raises(DataTableError, match=message):
        studio_tables.validate(changed, resource_index)


def test_studio(tables):
    studio = tables["studio"]
    assert [index for index, line in enumerate(studio["first_visit"]) if "beside" in line] == [5]
    assert [len(choice) for choice in studio["idle"]] == [3, 1]
    assert studio["entries"] == {"missing_notes": [], "picture_painting": []}


def test_pierre_idle_in_the_second_queue_fails(image):
    _, side_queue = studio_tables.QUEUES
    image.write_immediate((studio_tables.PIERRE_IDLE_QUEUE_VA, *clip_tables.PUSH_GLOBAL), side_queue)
    with pytest.raises(DataTableError, match="second queue"):
        studio_tables.read_studio(image)


def test_feelings(tables):
    table = tables["feelings"]
    assert table["classes"] == CLASSES
    assert list(itertools.chain(*table["paint_offsets"])) == PAINT_OFFSETS
    assert [index for index, clip in enumerate(table["question_openings"]) if not clip] == [SILENT_OPENING]
    first, *others = (int(clip) for clip in table["wrong_openings"])
    assert others == [first + 2, first + 4]
    assert [bool(variant["after"]) for variant in table["right"]] == [True, False]
    assert table["solved_for_class_two"] == 3


def test_silent_opening_must_exist(image):
    image.write_immediate(feelings_tables.SILENT_OPENING, 12)
    with pytest.raises(DataTableError, match="silent opening 12"):
        feelings_tables.read_table(image, {})


def test_figure_sheet_needs_every_feeling(tables, resource_index):
    sheets = resource_index[entries.ANIMATION]
    sheets[feelings_tables.FIGURE_SHEETS[0]] = sheets[sheet_with_other_count(sheets)]
    with pytest.raises(DataTableError, match="figure sheet"):
        studio_tables.validate(tables, resource_index)


def sheet_with_other_count(sheets):
    expected = feelings_tables.FEELING_COUNT
    return next(key for key, payload in sheets.items() if payload and animations.frame_count(payload) != expected)


def test_missing_notes(tables):
    table = tables["missing_notes"]
    assert [tune["phrases"] for tune in table["tunes"]] == [PHRASES] * missing_notes_tables.TUNE_COUNT
    titles = [int(tune["title"]) for tune in table["tunes"]]
    assert titles == list(range(titles[0], titles[0] + 20, 2))
    assert [int(tune["song"]) for tune in table["tunes"]] == [title + 1 for title in titles]
    assert [len(table[name]) for name in missing_notes_tables.ROUND_ROWS] == [5] * 3


def test_missing_phrase_fails(image, resource_index):
    resource_index[entries.TEXT][str(texts.MELODY_ID)] = melody_text(39)
    with pytest.raises(DataTableError, match="39 phrases"):
        missing_notes_tables.read_table(image, resource_index)


def test_picture_painting(tables):
    table = tables["picture_painting"]
    put_sounds, take_sounds = table["tool_put_sounds"], table["tool_take_sounds"]
    assert [int(taken) - int(put) for put, taken in zip(put_sounds, take_sounds, strict=True)] == [1] * 4
    assert [int(sound) - int(put_sounds[0]) for sound in put_sounds] == [0, 2, 4, 6]
    assert table["tour"].keys() == {"slots", "tools", "colors", "stamps"}


def test_other_color_count_fails(image):
    row = next(row for row, count in picture_painting_tables.COUNTS.items() if count == picture_painting_tables.COLOR_COUNT)
    image.write_immediate(row, 7)
    with pytest.raises(DataTableError, match="expected 8"):
        picture_painting_tables.read_table(image, {})


def test_retail_studio(retail_tables, retail_resources, track_of, pose_count_of):
    studio = retail_tables["studio"]
    assert len(studio["first_visit"]) == 13
    assert [index for index, line in enumerate(studio["first_visit"]) if "beside" in line] == [5]
    assert [len(speech) for speech in studio["arrivals"]] == [3] * 3
    assert [len(speech) for speech in studio["returns"]] == [1] * 3
    assert [len(studio[name]) for name in ("arrivals_done", "returns_done", "farewell")] == [3, 2, 2]
    hints = {speaker: [len(speech) for speech in variants] for speaker, variants in studio["hints"].items()}
    assert hints == {"pierre": [1], "rabbit": [1]}
    assert [[len(speech) for speech in choice] for choice in studio["idle"]] == [[1] * 3, [1]]
    assert studio["entries"] == {"missing_notes": [], "picture_painting": []}
    way_in = studio["first_visit"][0]
    assert way_in["speaker"] == "rabbit"
    assert all(speech[0] == way_in for speech in (*studio["arrivals"], studio["arrivals_done"]))
    pierre_idle = [int(speech[0]["clip"]) for speech in studio["idle"][0]]
    assert pierre_idle == list(range(pierre_idle[0], pierre_idle[0] + 3))
    speeches = clip_tables.inside_speeches(studio)
    assert_lines_fit(speeches, STUDIO_CHARACTERS, track_of, pose_count_of)
    _, resource_index = retail_resources
    clips = clip_tables.clip_kinds(line["clip"] for speech in speeches for line in speech)
    assert_spoken_with_tracks(clips[entries.SPEECH], resource_index)


def test_retail_feelings(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["feelings"]
    assert len(table["first_visit"]) == 6 and table["first_visit_question"] == []
    assert [[len(speech) for speech in table[name]] for name in ("greetings", "idle", "farewell")] == [
        [4] * 3,
        [1] * 3,
        [1] * 2,
    ]
    hints = {speaker: [len(speech) for speech in variants] for speaker, variants in table["hints"].items()}
    assert hints == {"rabbit": [1, 1], "singer": [1]}
    unseen = [*table["idle"], *table["farewell"], *table["hints"]["rabbit"]]
    assert {line["speaker"] for speech in unseen for line in speech} == {""}
    assert len(table["question_openings"]) == 9 and table["question_openings"].count("") == 1
    assert [len(table[name]) for name in feelings_tables.CLIP_LISTS] == [3, 7, 2]
    assert [len(form) for form in table["descriptions"]] == [7, 7]
    assert [len(feelings) for feelings in table["classes"]] == [4, 3]
    assert table["solved_for_class_two"] == 2
    assert len(table["paint_offsets"]) == 3 and table["paint_offsets"][0] == [0, 0]
    assert len(set(table["music"])) == 3
    seen = [
        [line for line in speech if line["speaker"]] for speech in feelings_tables.speeches_of(table) if speech not in unseen
    ]
    assert_lines_fit(seen, FEELINGS_CHARACTERS, track_of, pose_count_of)


def test_retail_missing_notes(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["missing_notes"]
    assert [len(tune["phrases"]) for tune in table["tunes"]] == [4] * 10
    phrases = [notes for tune in table["tunes"] for notes in tune["phrases"]]
    assert {len(notes) for notes in phrases} == set(range(3, 8))
    assert set(itertools.chain(*phrases)) == set(range(8))
    assert [len(table[name]) for name in (*missing_notes_tables.RUNS, *missing_notes_tables.ROUND_ROWS)] == [
        *(4, 7, 5, 7, 12, 3),
        *(8, 8, 8),
    ]
    assert [len(table[name]) for name in ("first_visit", "note_gestures", "help")] == [2, 8, 3]
    assert table["held_back_opening"] == 2
    _, resource_index = retail_resources
    gestures = missing_notes_tables.gestures_of(table)
    assert len(gestures) == 18 and not gestures & resource_index[entries.SPEECH].keys()
    assert_spoken_with_tracks(missing_notes_tables.voices_of(table), resource_index)
    assert track_of(table["playing_track"]).frame_count == 2
    assert len(missing_notes_tables.effects_of(table)) == 17
    tune_clips = [tune[name] for tune in table["tunes"] for name in ("title", "song")]
    mat_clips = [table["first_visit"][1], table["closing_gesture"], *tune_clips]
    pierre_clips = [table["first_visit"][0], table["playing_track"]]
    for sheet, clips, names in (
        (MAT_CHARACTER, mat_clips, MAT_LISTS),
        (PIERRE_CHARACTER, pierre_clips, PIERRE_LISTS),
    ):
        for clip in itertools.chain(clips, *(table[name] for name in names)):
            assert_fits(track_of(clip), pose_count_of(sheet))
    for gesture in (table["closing_gesture"], *table["round_gestures"], *table["note_gestures"]):
        track = track_of(gesture)
        assert track.pose(track.frame_count - 1) == 0
    for sheet in NOTE_SHEETS:
        assert animations.frame_count(resource_index[entries.ANIMATION][sheet]) == missing_notes_tables.NOTE_COUNT


def test_retail_picture_painting(retail_tables, retail_resources, track_of, pose_count_of):
    module = picture_painting_tables
    table = retail_tables["picture_painting"]
    assert [len(table[name]) for name in (*module.RUNS, *module.SLOT_RUN_VAS)] == [3, 2, 3, 6, 3, 4, 4]
    assert [len(table[name]) for name in module.EFFECT_LISTS] == [2, 2, 4, 4, 8, 2]
    assert len(table["painting_gestures"]) == 3
    assert table["idle"][1:] == table["hand_full"]
    _, resource_index = retail_resources
    gestures = module.gestures_of(table)
    assert len(gestures) == 8 and not set(gestures) & resource_index[entries.SPEECH].keys()
    assert_spoken_with_tracks(module.voices_of(table), resource_index)
    effects = set(module.effects_of(table))
    assert len(effects) == 26
    assert not effects & (resource_index[entries.SPEECH].keys() | resource_index[entries.TRACK].keys())
    for clip in (*gestures, *module.voices_of(table)):
        assert_fits(track_of(clip), pose_count_of(PAINTER_CHARACTER))
    sheets = resource_index[entries.ANIMATION]
    for count, keys in PAINTING_SHEETS.items():
        assert [animations.frame_count(sheets[key]) for key in keys] == [count] * len(keys)
    (tips,) = animations.decode_animation(sheets[BRUSH_TIP_SHEET]).frames
    assert len(tips.placements) == 3
