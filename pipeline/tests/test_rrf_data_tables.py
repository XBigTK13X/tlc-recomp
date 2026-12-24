import copy
import json
import os
import struct

import pytest

from pipeline.games.rrf import (
    clip_tables,
    data_tables,
    entries,
    extract,
    fingerprint,
    options_tables,
    progress_tables,
    resources,
    shell_tables,
    table_readers,
    texts,
    travel_tables,
    treehouse_tables,
    word_blends_tables,
)
from pipeline.games.rrf.table_readers import DataTableError
from pipeline.tests.rrf_shell_image import DATA_START, LETTER_COUNT, animation_frames, build_image
from pipeline.tests.rrf_store_image import store_resources
from pipeline.tests.rrf_studio_image import studio_resources
from pipeline.tests.rrf_treehouse_image import RECT_COUNTS, SPELLING_CLASSES, treehouse_resources
from pipeline.tests.rrf_workshop_image import workshop_resources
from pipeline.tests.test_rrf_animations import END, FRAME_END, animation

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RRF_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rrf")

MESSAGES = ["Drop %s?", "Too many."]


def still_frames(count):
    return animation(FRAME_END * count + END)


def build_resources(tables):
    found = {kind: {} for kind in (entries.ANIMATION, entries.PICTURE, entries.TEXT)}
    for module in data_tables.ACTIVITY_MODULES:
        for kind, keys in module.resource_keys_of(tables).items():
            found.setdefault(kind, {}).update(dict.fromkeys(keys, b""))
    return found


@pytest.fixture
def image():
    return build_image()


@pytest.fixture
def resource_index(image):
    messages = "\r\n".join(MESSAGES).encode("ascii") + b"\r\n"
    built = {
        entries.ANIMATION: {key: still_frames(count) for key, count in animation_frames(image).items()},
        entries.TEXT: {str(texts.DIALOG_MESSAGE_ID): messages},
    }
    for payloads_of_kind in (treehouse_resources(), store_resources(image), workshop_resources(), studio_resources()):
        for kind, payloads in payloads_of_kind.items():
            built.setdefault(kind, {}).update(payloads)
    for kind, keys in build_resources(data_tables.build_tables(image, built)).items():
        built[kind] = {**keys, **built.get(kind, {})}
    return built


@pytest.fixture
def tables(image, resource_index):
    built = data_tables.build_tables(image, resource_index)
    data_tables.validate_against_resources(built, resource_index)
    return built


def test_opening_and_strings(tables):
    assert tables["opening"] == {
        "company_logo": "movies/opening/one",
        "logo": "movies/opening/two",
        "opener": "movies/opening/three",
    }
    assert tables["ui_strings"] == {
        "copyright": "Someone",
        "remove_name_question": MESSAGES[0],
        "player_list_full": MESSAGES[1],
    }


def test_sign_in(tables):
    sign_in = tables["sign_in"]
    assert [sign_in[name] for name in shell_tables.SIGN_IN_NUMBERS] == [10, 6, 2]
    assert sign_in["button_keys"] == {"previous": [1], "next": [2], "erase": [3, 4], "enter": [5], "quit": [6]}
    assert sign_in["letter_keys"] == [[40, 50], [41, 51], [42]]
    assert len(sign_in["letter_sounds"]) == LETTER_COUNT


def test_player_buffer_must_fit(image):
    image.write_immediate(shell_tables.PLAYER_BUFFER_SIZE, 5)
    with pytest.raises(DataTableError, match="do not fill"):
        shell_tables.read_sign_in(image)


def test_unknown_sign_in_button_fails(image):
    image.write(shell_tables.KEY_BUTTON_TABLE_VA, struct.pack("<i", 1))
    with pytest.raises(DataTableError, match="unknown button"):
        shell_tables.read_sign_in(image)


def test_progress_clock(tables):
    clock = tables["progress_clock"]
    assert clock["rounds_per_hour"] == 4
    assert clock["activities"][0] == {
        "activity": "missing_words",
        "rounds": 8,
        "level_2_rounds": 2,
        "level_3_rounds": 7,
    }
    assert clock["activities"][1]["level_2_rounds"] == 1
    assert clock["hour_movies"][0] == "movies/hours/h01"
    assert clock["hour_movies"][-1] == "movies/hours/h12"
    assert [len(clock[name]) for name in progress_tables.CLOCK_VOICE_RUNS] == [2, 3]


def test_mark_of_another_activity_fails(image):
    address = progress_tables.CLOCK_MARKS["missing_words"][0]
    image.write_immediate((address, *table_readers.PUSH_BYTE), progress_tables.ACTIVITY_STATES["word_problems"])
    with pytest.raises(DataTableError, match="expected missing_words"):
        progress_tables.read_progress_clock(image)


def test_travel(tables):
    places = {place["place"]: place for place in tables["travel"]["places"]}
    assert places["treehouse"]["drawing_position"] == [20, 21]
    assert places["workshop"]["drawing_position"] == [10, 11]
    assert places["store"]["outbound_movie"] == "movies/trips/storein"
    assert places["store"]["return_movie_first_screen"] == places["store"]["return_movie_inside"]
    assert places["studio"]["return_movie_first_screen"] == "movies/trips/back3"
    assert places["studio"]["return_movie_inside"] == "movies/trips/back4"
    assert tables["travel"]["inside_trip"]["movie"] == "movies/trips/inside"


def test_hub_voices(tables):
    voices = tables["hub_voices"]
    assert [len(voices[name]) for name in ("welcome", "hints", "hours_left")] == [5, 3, 12]
    assert voices["hours_left_odds"] == 7


def test_unknown_arrival_fails(image):
    image.write(travel_tables.ARRIVAL_HANDLER_VA, struct.pack("<I", 5))
    with pytest.raises(DataTableError, match="arrives through"):
        travel_tables.read_travel(image)


def test_options(tables):
    options = tables["options"]
    assert [button["frame"] for button in options["menu"]["buttons"]] == [0, 2, 4, 6, 8, 10]
    assert [book["pages"] for book in options["books"]["books"]] == [2, 3, 4]
    assert (options["slides"]["count"], options["slides"]["slide_ms"]) == (6, 900)


def test_changed_code_fails(image, resource_index):
    image.write(options_tables.CLICK_SOUND_VA, b"\x90")
    with pytest.raises(DataTableError, match="unexpected instruction"):
        data_tables.build_tables(image, resource_index)


def test_tables_outside_their_section_fail(image):
    with pytest.raises(DataTableError, match="outside the DATA"):
        table_readers.read_string(image, progress_tables.ROUND_CLASS_VA)
    with pytest.raises(DataTableError, match="outside the CODE"):
        table_readers.require_code(image, DATA_START, b"")


def test_movie_names():
    assert table_readers.movie_key("Movies:Trips:One.smk") == "movies/trips/one"
    assert table_readers.movie_file_key("DATA/MOVIES/TRIPS/ONE.SMK") == "movies/trips/one"
    with pytest.raises(DataTableError, match="not a movie path"):
        table_readers.movie_key("USERS.DAT")


@pytest.mark.parametrize(
    "kind", [entries.ANIMATION, entries.PICTURE, entries.SOUND, entries.SPEECH, entries.TRACK, resources.MOVIE]
)
def test_missing_resource_fails(tables, resource_index, kind):
    needed = set()
    for module in data_tables.ACTIVITY_MODULES:
        needed |= module.resource_keys_of(tables).get(kind, set())
    del resource_index[kind][min(needed)]
    with pytest.raises(DataTableError, match=f"1 {kind} missing"):
        data_tables.validate_against_resources(tables, resource_index)


def change_rounds(tables):
    tables["progress_clock"]["activities"][0]["rounds"] += 1


def change_slot(tables):
    tables["travel"]["places"][0]["drawing_slot"] = 0


def change_hours(tables):
    tables["hub_voices"]["hours_left"].pop()


def change_keys(tables):
    tables["sign_in"]["letter_keys"][0][1] = tables["sign_in"]["letter_keys"][1][0]


def change_menu(tables):
    tables["options"]["menu"]["buttons"].pop()


def change_beside(tables):
    del tables["treehouse"]["first_visit"][4]["beside"]


def change_spelling(tables):
    tables["picture_spelling"]["words"][0]["class"] = 2


def change_phrase(tables):
    tables["missing_words"]["stories"][0][0][0]["phrases"][1]["other_clip"] = ""


def change_rect(tables):
    tables["missing_words"]["turn_rects"][0][0][2] = 640


def change_blend(tables):
    choices = tables["word_blends"]["words"][0][0][0]["choices"]
    choices[1]["blend"] = choices[0]["blend"]


@pytest.mark.parametrize(
    "change, message",
    [
        (change_rounds, "the clock needs"),
        (change_slot, "share a drawing slot"),
        (change_hours, "voice for every hour"),
        (change_keys, "presses two buttons"),
        (change_menu, "button sheet"),
        (change_beside, "beside the rest"),
        (change_spelling, "have classes"),
        (change_phrase, "2 right words"),
        (change_rect, "leaves the screen"),
        (change_blend, "same blend twice"),
    ],
)
def test_validate_rejects(tables, resource_index, change, message):
    changed = copy.deepcopy(tables)
    change(changed)
    with pytest.raises(DataTableError, match=message):
        data_tables.validate_against_resources(changed, resource_index)


def test_hd_entry_wins():
    def entry(payload):
        return {"flag": 0, "kind": "XXXX", "declared_size": len(payload), "payload": payload}

    loaded = {
        "entries": {"HD": {1: entry(b"first")}, "CD": {1: entry(b"second"), 2: entry(b"third")}},
        "movies": {"DATA/MOVIES/TRIPS/ONE.SMK": b"movie"},
    }
    assert resources.collect(loaded) == {
        entries.TEXT: {"1": b"first", "2": b"third"},
        resources.MOVIE: {"movies/trips/one": b"movie"},
    }


def test_treehouse(tables):
    treehouse = tables["treehouse"]
    assert ["beside" in line for line in treehouse["first_visit"]].index(True) == 4
    assert treehouse["returns"][0][0]["speaker"] == "owl"
    assert len({speech[0]["clip"] for speech in (*treehouse["arrivals"], treehouse["arrivals_done"])}) == 1
    assert treehouse["entries"] == {"missing_words": [], "word_blends": []}


def test_unknown_speaker_and_pick_fail(image):
    image.write_immediate((treehouse_tables.WAY_IN_VA - 8, *clip_tables.PUSH_GLOBAL), 0x00440000)
    with pytest.raises(DataTableError, match="unknown speaker"):
        treehouse_tables.read_treehouse(image)
    image.write_immediate((0x00418518, *table_readers.PUSH_BYTE), 4)
    with pytest.raises(DataTableError, match="picks from 4"):
        treehouse_tables.read_treehouse(image)


def test_picture_spelling(tables):
    table = tables["picture_spelling"]
    assert [word["class"] for word in table["words"]] == SPELLING_CLASSES
    assert table["words"][1]["word_clip"] == "20102"
    assert table["words"][1]["questions"][1] == {
        "word": "pup",
        "right": "u",
        "wrong": ["k", "t"],
        "wrong_clips": ["20207", "20208"],
    }
    assert [line["speaker"] for line in table["first_visit"]] == ["talker"] * 4 + ["rabbit"]
    assert table["first_visit"][:4] == table["first_visit_question"]


def test_missing_words(tables):
    table = tables["missing_words"]
    first, second, third = table["stories"][1][1][2]["phrases"]
    assert (first["before"], first["blank"], first["other_clip"]) == ("Aa", -1, "")
    assert (second["before"], second["after"], second["blank"]) == ("b ", " c", 0)
    assert all(second[name] for name in ("clip", "other_clip", "before_clip", "after_clip"))
    assert (third["blank"], third["other_clip"], third["after_clip"]) == (1, "", "")
    choices = table["stories"][0][0][0]["choices"]
    assert [choice["main_for"] for choice in choices] == [0, -1, 1, -1]
    assert [choice["clip"] for choice in choices] == ["9000", "9002", "9001", ""]
    assert [choice["owl_clip"] for choice in choices] == ["9500", "9502", "9501", ""]
    assert [len(row) for row in table["turn_rects"]] == RECT_COUNTS


def test_word_blends(tables):
    table = tables["word_blends"]
    parts = [[(word["before"], word["after"]) for word in level[0]] for level in table["words"]]
    assert parts == [[("", "z")], [("z", "")], [("z", "z")]]
    assert [level[1][0]["clip"] for level in table["words"]] == ["10103", "10105", "10104"]
    assert table["words"][0][5][0]["choices"][1] == {"blend": 0, "clip": "10246"}
    assert table["hints"][2][-1] == ["owl", "word"]
    base = int(table["explanations"][0][0][1][1])
    assert [[int(speech[1][1]) - base for speech in level] for level in table["explanations"]] == [[0, 3], [1, 4], [2, 5]]
    assert [reward["after"][0][0] for reward in table["rewards"]] == ["owl", "helper", "owl", "owl"]
    assert table["rewards"][2]["after"] == table["rewards"][3]["after"]


@pytest.mark.parametrize("word, column", [("zaz", 0), ("qaz", 1), ("zqaz", 2), ("qa", 0)])
def test_word_without_its_blend_fails(word, column):
    with pytest.raises(DataTableError, match="lacks its blend"):
        word_blends_tables.split_word(word, "qa", column)


@pytest.fixture(scope="module")
def retail_resources():
    if not os.path.isdir(RRF_RETAIL_ROOT):
        pytest.skip("RRF retail files are not present")
    loaded = extract.load(RRF_RETAIL_ROOT)
    return loaded["file_bytes"][fingerprint.EXECUTABLE], resources.collect(loaded)


@pytest.fixture(scope="module")
def retail_tables(retail_resources):
    return data_tables.extract(*retail_resources)


def test_retail_shell(retail_tables):
    assert json.loads(json.dumps(retail_tables)) == retail_tables
    sign_in = retail_tables["sign_in"]
    assert (sign_in["player_limit"], sign_in["name_length_limit"], sign_in["visible_names"]) == (99, 15, 3)
    assert len(sign_in["letter_keys"]) == 27
    assert set(sign_in["button_keys"]) == set(shell_tables.BUTTONS) - {"new"}
    assert set(retail_tables["ui_strings"]) == {"copyright", *shell_tables.DIALOG_LINES}
    assert retail_tables["ui_strings"]["remove_name_question"].count("%s") == 1


def test_retail_progress_clock(retail_tables):
    clock = retail_tables["progress_clock"]
    assert (clock["total_rounds"], clock["final_hour"], clock["rounds_per_hour"]) == (48, 12, 4)
    thresholds = {(row["rounds"], row["level_2_rounds"], row["level_3_rounds"]) for row in clock["activities"]}
    assert thresholds == {(8, 2, 6), (4, 1, 3)}
    assert (len(clock["early_voices"]), len(clock["late_voices"]), clock["halfway_rounds"]) == (4, 5, 24)
    assert len(clock["clock_marks"]) == len(clock["picture_marks"]) == 7


def test_retail_travel(retail_tables):
    travel = retail_tables["travel"]
    movies = {travel["inside_trip"]["movie"]}
    for place in travel["places"]:
        movies |= {place["outbound_movie"], place["return_movie_first_screen"], place["return_movie_inside"]}
        assert len(place["return_voices"]) == 4
    assert len(movies) == len(fingerprint.MOVIE_NAMES["TRANSIT"])
    split = [place for place in travel["places"] if place["return_movie_first_screen"] != place["return_movie_inside"]]
    assert [place["place"] for place in split] == ["studio"]


def test_retail_options(retail_tables):
    options = retail_tables["options"]
    assert [book["pages"] for book in options["books"]["books"]] == [4, 2, 5]
    assert options["slides"]["count"] == 13
