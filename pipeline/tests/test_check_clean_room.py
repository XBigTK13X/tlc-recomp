import importlib.util
import json
import os
import zipfile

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
