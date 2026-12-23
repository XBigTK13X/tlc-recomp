import copy
import itertools

import pytest

from pipeline.games.rrf import (
    clip_tables,
    coin_counter_tables,
    data_tables,
    entries,
    sounds,
    texts,
    week_days_tables,
    word_problems_tables,
)
from pipeline.games.rrf.table_readers import DataTableError
from pipeline.tests.rrf_store_image import (
    HOP_FRAMES,
    ROLL_IN_EDGES,
    ROLL_OUT_EDGES,
    WEEK_ROWS,
    coins_of,
    price_of,
    price_text,
)
from pipeline.tests.test_rrf_data_tables import image, resource_index, retail_resources, retail_tables, tables
from pipeline.tests.test_rrf_treehouse_tables import assert_fits, pose_count_of, track_of

STORE_CHARACTERS = {"cub": "2903", "papa_bear": "2904", "rabbit": "2905"}
WEEK_CHARACTERS = {"singer": "2036", "turtle": "2037", "rabbit": "2038"}


def assert_lines_fit(speeches, characters, track_of, pose_count_of):
    pose_counts = {speaker: pose_count_of(sheet) for speaker, sheet in characters.items()}
    for line in itertools.chain(*speeches):
        assert_fits(track_of(line["clip"]), pose_counts[line["speaker"]])


def can_pay(price, values, counts):
    amounts = {0}
    for value, count in zip(values, counts, strict=True):
        amounts = {amount + value * used for amount in amounts for used in range(count + 1)}
    return price in amounts


def change_store_beside(tables):
    del tables["store"]["first_visit"][1]["beside"]


def change_arrival(tables):
    tables["store"]["arrivals"][0].pop(0)
    tables["store"]["arrivals"][0][0]["speaker"] = "cub"


def change_week_row(tables):
    tables["week_days"]["rows"][0][0][1] = 0


def change_hop(tables):
    tables["week_days"]["hop"]["days"][-1]["frame"] = HOP_FRAMES[-1] + 1


def change_ring(tables):
    tables["word_problems"]["kinds"][0]["ring"] = 0


def change_roll_in(tables):
    tables["word_problems"]["roll_in_edges"].pop()


def change_roll_out(tables):
    tables["word_problems"]["roll_out_edges"].reverse()


def change_coin(tables):
    tables["coin_counter"]["values"].reverse()


def change_price(tables):
    tables["coin_counter"]["levels"][0]["prices"][0][0][0] = 101


def change_present(tables):
    presents = tables["coin_counter"]["presents"]
    presents[0]["sheet"] = presents[1]["sheet"]


@pytest.mark.parametrize(
    "change, message",
    [
        (change_store_beside, "store visit needs 2 lines"),
        (change_arrival, "store arrival starts with cub"),
        (change_week_row, "cannot miss the days"),
        (change_hop, "hop ends before"),
        (change_ring, "have the rings"),
        (change_roll_in, "own place"),
        (change_roll_out, "one direction"),
        (change_coin, "are worth"),
        (change_price, "cannot all be said"),
        (change_present, "look the same"),
    ],
)
def test_validate_rejects(tables, resource_index, change, message):
    changed = copy.deepcopy(tables)
    change(changed)
    with pytest.raises(DataTableError, match=message):
        data_tables.validate_against_resources(changed, resource_index)


def test_store(tables):
    store = tables["store"]
    assert [index for index, line in enumerate(store["first_visit"]) if "beside" in line] == [1, 12]
    assert store["entries"].keys() == {"word_problems", "coin_counter"}
    assert [speech[0]["speaker"] for speech in store["hints"]["cub"]] == ["cub"] * 4
    first_clip = int(store["hints"]["cub"][0][0]["clip"])
    assert [int(speech[0]["clip"]) - first_clip for speech in store["hints"]["cub"]] == [0, 1, 2, 3]
    assert [line["speaker"] for line in store["idle"][0][0]] == ["cub", "papa_bear", "rabbit"]


def test_week_days(tables):
    table = tables["week_days"]
    assert table["places"][-1] == [12, 13] and table["waiting_spots"] == [[0, 1], [2, 3], [4, 5]]
    assert table["rows"] == [[days[:3]] * 4 for days in WEEK_ROWS]
    assert [day["frame"] for day in table["hop"]["days"]] == HOP_FRAMES
    for first, second in table["wrong"]:
        assert first[1] == table["wrong"][0][0][1] and second[0] == table["wrong"][0][1][0]
    for variant, line in ((0, 0), (1, 1)):
        clips = [int(variants[variant][line]["clip"]) for variants in table["wrong"]]
        assert clips == list(range(clips[0], clips[0] + 7))


def test_different_idle_line_fails(image, resource_index):
    image.write_key(week_days_tables.IDLE_VA)
    with pytest.raises(DataTableError, match="idle line"):
        week_days_tables.read_table(image, resource_index)


def test_word_problems(tables):
    table = tables["word_problems"]
    assert [kind["ring"] for kind in table["kinds"]] == [5, 4, 3, 2, 1, 0]
    assert (table["roll_in_edges"], table["roll_out_edges"]) == (ROLL_IN_EDGES, ROLL_OUT_EDGES)
    assert (table["two_places"], table["three_places"], table["answer_place"]) == ([10, 20], [11, 21, 31], 40)
    questions = [int(clip) for pair in table["take"]["questions"] for clip in pair]
    assert questions == list(range(questions[0], questions[0] + 4))


@pytest.mark.parametrize(
    "row, message",
    [(word_problems_tables.CUB_NUMBER_ROWS[1], "and its copies"), (word_problems_tables.ROLL_IN[1], "own place")],
)
def test_word_problems_mismatch_fails(image, resource_index, row, message):
    image.write_immediate(row, 1)
    with pytest.raises(DataTableError, match=message):
        table = word_problems_tables.read_table(image, resource_index)
        word_problems_tables.validate(table, resource_index)


def test_coin_counter(tables):
    table = tables["coin_counter"]
    assert table["values"] == [1, 2, 3, 4]
    level = table["levels"][1]
    assert level["prices"][2][1] == [price_of(2, 7, column) for column in range(8)]
    assert level["coins"][3][2] == [coins_of(2, 14, column) for column in range(8)]
    sheets = [int(present["sheet"]) for present in table["presents"]]
    assert [sheet - sheets[0] for sheet in sheets] == [0, 2, 1, 3]
    assert len(set(table["coin_sounds"])) == 4


def test_coin_sound_from_another_variable_fails(image):
    load, play = coin_counter_tables.COIN_SOUND_VAS[0]
    image.write_immediate((play, *clip_tables.PUSH_GLOBAL), 0)
    with pytest.raises(DataTableError, match="loaded at"):
        clip_tables.read_loaded_key(image, load, play)


def test_missing_price_level_fails(image, resource_index):
    resource_index[entries.TEXT][str(texts.PRICE_ID)] = price_text((1, 2))
    with pytest.raises(DataTableError, match="levels"):
        coin_counter_tables.read_table(image, resource_index)


def test_retail_store(retail_tables, track_of, pose_count_of):
    store = retail_tables["store"]

    def beside_count(speech):
        return sum("beside" in line for line in speech)

    assert (len(store["first_visit"]), beside_count(store["first_visit"])) == (15, 2)
    assert [len(speech) for speech in store["arrivals"]] == [3, 6, 3]
    assert [len(speech) for speech in store["returns"]] == [1] * 3
    assert [len(store[name]) for name in ("arrivals_done", "returns_done", "farewell")] == [4, 3, 2]
    hints = store["hints"]
    assert {speaker: [len(speech) for speech in variants] for speaker, variants in hints.items()} == {
        "cub": [1] * 4,
        "papa_bear": [2],
        "rabbit": [2],
    }
    assert beside_count(hints["papa_bear"][0]) == 1
    ((idle,),) = store["idle"]
    assert (len(idle), beside_count(idle)) == (3, 1)
    assert [len(speech) for speech in store["entries"].values()] == [1, 1]
    assert store["entries"]["word_problems"] == store["entries"]["coin_counter"]
    assert len({speech[0]["clip"] for speech in hints["cub"]}) == 4
    speeches = [store[name] for name in ("first_visit", "arrivals_done", "returns_done", "farewell")]
    speeches += [*store["arrivals"], *store["returns"], *itertools.chain(*hints.values()), idle]
    speeches += store["entries"].values()
    way_in = store["first_visit"][0]
    assert way_in["speaker"] == "rabbit"
    assert all(speech[0] == way_in for speech in (*store["arrivals"], store["arrivals_done"]))
    assert_lines_fit(speeches, STORE_CHARACTERS, track_of, pose_count_of)


def test_retail_week_days(retail_tables, track_of, pose_count_of):
    table = retail_tables["week_days"]
    assert (len(table["places"]), len(table["waiting_spots"]), len(table["wildlife_sounds"])) == (7, 3, 3)
    assert [[sum(day >= 0 for day in row) for row in rows] for rows in table["rows"]] == [[2] * 4, [3] * 4]
    assert not {0, 6} & set(itertools.chain(*itertools.chain(*table["rows"])))
    assert [len(table["first_visit"]), *(len(speech) for speech in table["greetings"])] == [5] * 3
    assert [[len(speech) for speech in variants] for variants in table["wrong"]] == [[2, 2]] * 7
    assert len({variant[index]["clip"] for variants in table["wrong"] for index, variant in enumerate(variants)}) == 14
    assert len({day["clip"] for day in table["hop"]["days"]}) == 7
    speeches = [table[name] for name in ("first_visit", "first_visit_question", "solved_lines")]
    speeches += [*table["greetings"], *table["farewell"], *itertools.chain(*table["wrong"]), table["hop"]["days"]]
    speeches += itertools.chain(*table["hints"].values())
    speeches.append([{"speaker": "rabbit", "clip": table["hop"]["track"]}])
    assert_lines_fit(speeches, WEEK_CHARACTERS, track_of, pose_count_of)


def test_retail_word_problems(retail_tables, retail_resources):
    table = retail_tables["word_problems"]
    kinds = table["kinds"]
    assert len({clip for kind in kinds for clip in (kind["singular"], kind["plural"])}) == 2 * len(kinds) == 12
    assert [len(table[name]) for name in ("rewards", "roll_in_edges", "roll_out_edges")] == [8, 17, 10]
    names = ("first_visit", "greetings", "new_story", "praise", "between", "colors")
    assert [len(table[name]) for name in names] == [3, 5, 3, 2, 2, 4]
    assert [len(table["add"][name]) for name in ("openers", "questions")] == [2, 3]
    assert [len(pair) for pair in table["take"]["questions"]] == [2, 2]
    assert len(table["two_places"]) == 2 and len(table["three_places"]) == 3
    assert sorted((*table["three_places"], table["answer_place"])) == [*table["three_places"], table["answer_place"]]
    _, resource_index = retail_resources
    gestures = set(table["gestures"].values())
    assert gestures <= resource_index[entries.TRACK].keys()
    for clip in word_problems_tables.clips_of(table) - gestures:
        assert sounds.decode_speech(resource_index[entries.SPEECH][clip]).track is not None


def test_retail_coin_counter(retail_tables, retail_resources):
    table = retail_tables["coin_counter"]
    assert [len(table[name]) for name in ("values", "levels", "coin_places", "coin_sounds")] == [4, 3, 4, 4]
    for level in table["levels"]:
        assert [[len(row) for row in stand] for stand in level["prices"]] == [[8] * 3] * 4
        assert [[len(row) for row in stand] for stand in level["coins"]] == [[8] * 4] * 4
        for prices, coins in zip(level["prices"], level["coins"], strict=True):
            assert all(0 <= count <= 16 for row in coins for count in row)
            for row, column in itertools.product(prices, range(8)):
                assert can_pay(row[column], table["values"], [kind[column] for kind in coins])
    assert not any(itertools.chain(*(stand[-1] for stand in table["levels"][0]["coins"])))
    names = "first_visit greeting_ends explain_choosing explain_paying idle_choosing chosen chosen_next show"
    assert [len(table[name]) for name in names.split()] == [2, 3, 2, 1, 2, 3, 2, 4]
    assert [len(speech) for speech in table["first_visit"]] == [3, 1]
    assert [len({present[name] for present in table["presents"]}) for name in ("sheet", "rabbit")] == [4, 4]
    _, resource_index = retail_resources
    for clip in coin_counter_tables.clips_of(table):
        assert sounds.decode_speech(resource_index[entries.SPEECH][clip]).track is not None


@pytest.mark.parametrize("amount, clip_count", [(1, 2), (2, 2), (19, 2), (20, 2), (21, 3), (90, 2), (99, 3), (100, 1)])
def test_money_clips(amount, clip_count):
    money = {"ones": 1000, "tens": 2000, "hundred": "3000", "one_cent": "4000", "cents": "5000"}
    clips = coin_counter_tables.money_clips(money, amount)
    assert len(clips) == clip_count
    assert clips[-1] == {1: "4000", 100: "3000"}.get(amount, "5000")
