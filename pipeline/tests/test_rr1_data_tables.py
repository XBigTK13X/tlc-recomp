import os
import string

import pytest

from pipeline.games.rr1 import data_tables


@pytest.fixture(scope="module")
def rr1_tables(rr1_game_dir):
    return data_tables.extract(os.path.join(rr1_game_dir, "RR32.EXE"))


def test_words(rr1_tables):
    words = rr1_tables["words"]
    assert len(words) == 214
    assert all(len(word) == 3 and set(word) <= set(string.ascii_lowercase) for word in words)


def test_masks(rr1_tables):
    assert len(rr1_tables["slot_masks"]) == 3
    assert len(rr1_tables["sorter_masks"]) == 3
    for mask in rr1_tables["slot_masks"]:
        assert len(mask) == 26
        assert set(mask) <= set(string.ascii_lowercase + "_-")
    for mask in rr1_tables["sorter_masks"]:
        assert len(mask) == 26
        assert set(mask) <= {"0", "1"}


def test_sort_tutorial(rr1_tables):
    tutorial = rr1_tables["sort_tutorial"]
    pattern = tutorial["pattern"]
    assert len(pattern) == 3
    assert len([character for character in pattern if character != "_"]) == 1
    assert len(tutorial["words"]) == 3
    assert all(len(word) == 3 and set(word) <= set(string.ascii_lowercase) for word in tutorial["words"])


def test_train_tutorial(rr1_tables):
    stages = rr1_tables["train_tutorial"]
    assert len(stages) == 3
    for stage in stages:
        assert len(stage["choices"]) == 3
        assert len(stage["cars"]) == 4
        assert all(len(word) == 3 and set(word) <= set(string.ascii_lowercase) for word in stage["choices"])
        assert len(stage["cars"][0]) == 3
        assert all(car == "" or len(car) == 3 for car in stage["cars"])
    assert stages[2]["cars"][1] != ""


def test_word_picture_groups(rr1_tables, rr1_resources):
    groups = rr1_tables["word_picture_groups"]
    assert len(groups) == 9
    assert [len(group) for group in groups] == [9, 8, 8, 6, 7, 9, 7, 6, 10]
    assert sum(len(group) for group in groups) == 70
    for group in groups:
        for record in group:
            assert len(record["word"]) == 3
            assert 7000 <= record["picture_id"] <= 7089
            assert 7100 <= record["base_sound_effect_id"] <= 7185
            assert record["sound_effect_count"] >= 1
    data_tables.validate_against_resources(rr1_tables, set(rr1_resources["ASEQ"]), set(rr1_resources["SND"]))


def test_missing_picture_is_rejected(rr1_tables, rr1_resources):
    sheet_keys = set(rr1_resources["ASEQ"])
    first_picture = rr1_tables["word_picture_groups"][0][0]["picture_id"]
    sheet_keys.discard(f"RR1_256:{first_picture}")
    with pytest.raises(data_tables.DataTableError):
        data_tables.validate_against_resources(rr1_tables, sheet_keys, set(rr1_resources["SND"]))
