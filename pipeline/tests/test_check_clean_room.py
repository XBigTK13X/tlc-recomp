import importlib.util
import json
import os
import shutil
import subprocess
import sys
import zipfile

import pytest

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CHECKER_PATH = os.path.join(REPO_ROOT, "tools", "check_clean_room.py")

FIXTURE_TABLES = {
    "fixture_groups": {"level_0": [[{"sound_id": 1, "word": "zab"}, {"sound_id": 2, "word": "zac"}], [{"sound_id": 3, "word": "zad"}, {"sound_id": 4, "word": "zah"}, {"sound_id": 5, "word": "zai"}]]},
    "fixture_names": [{"name": "Zae", "suffix": 0}, {"name": "Zaf", "suffix": 1}, {"name": "Zag", "suffix": 2}],
    "fixture_list": ["qa", "", "qb", "qc", "qd", "qe", "qf"],
    "fixture_numbers": [{"start": 1, "count": 2}],
}


def load_checker():
    spec = importlib.util.spec_from_file_location("check_clean_room", CHECKER_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def write_fixture_pack(pack_path):
    with zipfile.ZipFile(pack_path, "w") as archive:
        archive.writestr("data/tables.json", json.dumps(FIXTURE_TABLES))


def fixture_runs(tmp_path):
    checker = load_checker()
    pack_path = os.path.join(str(tmp_path), "fixture.tlczip")
    write_fixture_pack(pack_path)
    return checker, checker.load_table_runs(pack_path)


def test_five_entry_run_in_retail_order_fails(tmp_path):
    checker, runs = fixture_runs(tmp_path)
    content = b'const NAMES = ["zab", "zac", "Zad", "zah", "zai"]\n'
    problems = checker.check_path("portal/game/rr2/rr2_words.gd", content, runs)
    assert any("consecutive retail word or name table entries" in problem for problem in problems)


def test_empty_entries_are_skipped_and_case_ignored(tmp_path):
    checker, runs = fixture_runs(tmp_path)
    problems = checker.check_path("pipeline/notes.md", b"QA qb QC qd QE\n", runs)
    assert any("consecutive" in problem for problem in problems)


def test_shorter_or_reordered_runs_pass(tmp_path):
    checker, runs = fixture_runs(tmp_path)
    assert checker.check_path("a.md", b"zab zac zad Zae\n", runs) == []
    assert checker.check_path("a.md", b"zab zad zac Zae Zaf\n", runs) == []
    assert checker.check_path("a.md", b"zab zac zad Zae Zaf\n", set()) == []


def test_numbers_are_not_entries():
    checker = load_checker()
    assert checker.table_sequences(FIXTURE_TABLES["fixture_numbers"]) == []
    assert checker.table_sequences(FIXTURE_TABLES["fixture_names"]) == ["Zae", "Zaf", "Zag"]


STORY_WORDS = "zed yak wim vat urn tog sap rig quo pod"
FIXTURE_TEXT_ENTRIES = {
    "data/tables.json": {"ui_strings": {"fixture_prompt": "one two three four five six seven eight"}, "fixture_list": [{"text": "red ox"}, {"text": "bee"}, {"text": "cat"}, {"text": "dog"}, {"text": "elk"}]},
    "data/texts.json": {"FIXTURE:1": {"shape": "prose", "text": STORY_WORDS}},
    "data/phrases.json": {"FIXTURE:2": ["ab cd", "ef gh", "ij kl", "mn op"]},
}


def write_text_pack(pack_path):
    with zipfile.ZipFile(pack_path, "w") as archive:
        for entry, document in FIXTURE_TEXT_ENTRIES.items():
            archive.writestr(entry, json.dumps(document))


def check_repository(tmp_path, tracked_text):
    repo_root = str(tmp_path)
    pack_directory = os.path.join(repo_root, "portal", "retail")
    os.makedirs(pack_directory)
    write_text_pack(os.path.join(pack_directory, "rr3.tlczip"))
    shutil.copy(CHECKER_PATH, os.path.join(repo_root, "checker.py"))
    with open(os.path.join(repo_root, "notes.md"), "w", encoding="utf-8") as handle:
        handle.write(tracked_text)
    subprocess.run(["git", "init", "-q"], cwd=repo_root, check=True)
    subprocess.run(["git", "add", "notes.md"], cwd=repo_root, check=True)
    return subprocess.run([sys.executable, "checker.py"], cwd=repo_root, capture_output=True, text=True)


@pytest.mark.parametrize("file_name", ["tone.ogg", "tone.OGA"])
def test_staged_vorbis_file_fails_the_check(tmp_path, file_name):
    with open(os.path.join(str(tmp_path), file_name), "wb") as handle:
        handle.write(b"synthetic")
    subprocess.run(["git", "init", "-q"], cwd=str(tmp_path), check=True)
    subprocess.run(["git", "add", file_name], cwd=str(tmp_path), check=True)
    completed = check_repository(tmp_path, "nothing retail\n")
    assert completed.returncode == 1
    assert f"{file_name}: forbidden extension" in completed.stderr


def test_eight_word_story_run_fails_the_check(tmp_path):
    completed = check_repository(tmp_path, "Yak, wim; VAT urn tog sap rig quo.\n")
    assert completed.returncode == 1
    assert "notes.md" in completed.stderr


def test_seven_word_story_run_passes(tmp_path):
    completed = check_repository(tmp_path, "yak wim vat urn tog sap rig\n")
    assert completed.returncode == 0, completed.stderr


@pytest.mark.parametrize("content", [
    b"one two three four five six seven eight\n",
    b"ab cd ef gh ij kl mn op\n",
    b'["red ox", "bee", "cat", "dog", "elk"]\n',
])
def test_interface_phrase_and_list_runs_fail(tmp_path, content):
    checker = load_checker()
    pack_path = os.path.join(str(tmp_path), "rr3.tlczip")
    write_text_pack(pack_path)
    assert checker.check_path("notes.md", content, None, checker.load_text_runs(pack_path))


def test_pipeline_authored_table_labels_are_not_retail_text():
    checker = load_checker()
    tables = {"menu": [{"choice": "red", "frame": 0}, {"choice": "bee", "note": "kept"}]}
    assert checker.without_fields(tables, {"choice"}) == {"menu": [{"frame": 0}, {"note": "kept"}]}


def test_speaker_labels_are_authored_in_the_rrf_pack():
    checker = load_checker()
    tables = {"speeches": [{"speaker": name, "text": f"word{name}"} for name in ("ant", "bat", "cow", "doe", "eel")]}
    kept = checker.without_fields(tables, checker.AUTHORED_TABLE_FIELDS["rrf.tlczip"])
    assert kept == {"speeches": [{"text": f"word{name}"} for name in ("ant", "bat", "cow", "doe", "eel")]}


def test_resource_keys_are_not_table_text():
    checker = load_checker()
    keys = [f"BOX:{number}" for number in range(8)]
    assert checker.entry_runs(keys) == set()
    assert (b"ant", b"bat", b"cow", b"doe", b"eel") in checker.entry_runs(keys + ["ant", "bat", "cow", "doe", "eel"])
