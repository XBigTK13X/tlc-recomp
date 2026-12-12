import os
import subprocess
import sys

import pytest

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
VALIDATOR = os.path.join(REPO_ROOT, "tools", "validate_repo.py")
GAME_DIRECTORY = os.path.join("portal", "game", "rr1")


def run_validator(repo_root):
    return subprocess.run(
        [sys.executable, VALIDATOR, repo_root],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        check=False,
    )


def write_game_files(repo_root, name_table_text, screen_text):
    directory = os.path.join(repo_root, GAME_DIRECTORY)
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "rr1_assets.gd"), "w", encoding="utf-8") as handle:
        handle.write(name_table_text)
    with open(os.path.join(directory, "screen.gd"), "w", encoding="utf-8") as handle:
        handle.write(screen_text)


NAME_TABLE = 'class_name Rr1Assets\nconst ENTRANCE_BACKGROUND = "RR1_256:601"\n'
CLEAN_SCREEN = (
    "extends Node\n"
    "func enter(stage, actor, code: int) -> void:\n"
    "\tstage.set_background(Rr1Assets.ENTRANCE_BACKGROUND)\n"
    "\tactor.play(Rr1Assets.SignInPlayButtonTrack.ACTIVE)\n"
    "\tactor.set_base_position(Vector2i(400, 350))\n"
    "\tif code == Rr1Assets.MATCH_CALLBACK_STOP_SOUND:\n"
    "\t\treturn\n"
)


def test_clean_game_script_passes(tmp_path):
    write_game_files(str(tmp_path), NAME_TABLE, CLEAN_SCREEN)
    result = run_validator(str(tmp_path))
    assert result.returncode == 0, result.stdout


@pytest.mark.parametrize(
    "bad_line, message",
    [
        ('\tstage.set_background("RR1_256:601")\n', "raw resource id outside the game's name table"),
        ('\tstage.create_actor("SORT256" + ":" + str(4010), 10)\n', "bare resource id literal passed to a loader"),
        ('\tvar key = Rr1Assets.resource_key("RR1_SND", 611)\n', "bare resource id literal passed to a loader"),
        ("\tactor.play(1)\n", "numeric track index literal"),
        ("\tactor.show_still(0)\n", "numeric track index literal"),
        ("\tif code == -500:\n\t\treturn\n", "numeric callback code comparison"),
        ("\tmatch code:\n\t\t-4100:\n\t\t\treturn\n", "numeric callback code comparison"),
    ],
)
def test_forbidden_game_script_lines_fail(tmp_path, bad_line, message):
    write_game_files(str(tmp_path), NAME_TABLE, CLEAN_SCREEN + bad_line)
    result = run_validator(str(tmp_path))
    assert result.returncode == 1
    assert message in result.stdout
    assert "screen.gd" in result.stdout


def test_name_table_may_hold_raw_ids(tmp_path):
    write_game_files(str(tmp_path), NAME_TABLE + 'const WALK_UP_SPEECH = "RR1_SND:611"\n', CLEAN_SCREEN)
    result = run_validator(str(tmp_path))
    assert result.returncode == 0, result.stdout


def test_layer_numbers_are_not_resource_ids(tmp_path):
    write_game_files(str(tmp_path), NAME_TABLE, CLEAN_SCREEN + "\tstage.create_actor(Rr1Assets.ENTRANCE_BACKGROUND, 150)\n")
    result = run_validator(str(tmp_path))
    assert result.returncode == 0, result.stdout


def write_rr2_files(repo_root, name_table_text, screen_text):
    directory = os.path.join(repo_root, "portal", "game", "rr2")
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "rr2_assets.gd"), "w", encoding="utf-8") as handle:
        handle.write(name_table_text)
    with open(os.path.join(directory, "rr2_screen.gd"), "w", encoding="utf-8") as handle:
        handle.write(screen_text)


RR2_NAME_TABLE = 'class_name Rr2Assets\nconst WORD_MINE_BACKGROUND = "WM:11000"\nconst SPEECH = "WMSOUND1:12300"\n'


@pytest.mark.parametrize("raw_id", ["WM:11000", "WMSOUND2:11824", "VP:9100", "DANCESND:5000", "RR2_256:500", "MATCHSFX:6815"])
def test_rr2_raw_ids_outside_name_table_fail(tmp_path, raw_id):
    write_rr2_files(str(tmp_path), RR2_NAME_TABLE, f'extends Node\nfunc enter(stage) -> void:\n\tstage.set_background("{raw_id}")\n')
    result = run_validator(str(tmp_path))
    assert result.returncode == 1
    assert "raw resource id outside the game's name table" in result.stdout
    assert "rr2_screen.gd" in result.stdout


def test_rr2_name_table_may_hold_raw_ids(tmp_path):
    write_rr2_files(str(tmp_path), RR2_NAME_TABLE, "extends Node\nfunc enter(stage) -> void:\n\tstage.set_background(Rr2Assets.WORD_MINE_BACKGROUND)\n")
    result = run_validator(str(tmp_path))
    assert result.returncode == 0, result.stdout


@pytest.mark.parametrize("call", ["play(2)", "show_still(0)"])
def test_rr2_numeric_track_literal_fails(tmp_path, call):
    write_rr2_files(str(tmp_path), RR2_NAME_TABLE, f"extends Node\nfunc enter(actor) -> void:\n\tactor.{call}\n")
    result = run_validator(str(tmp_path))
    assert result.returncode != 0
    assert "numeric track index literal" in result.stdout


def write_rr3_screen(repo_root, screen_text):
    directory = os.path.join(repo_root, "portal", "game", "rr3")
    os.makedirs(directory, exist_ok=True)
    with open(os.path.join(directory, "rr3_assets.gd"), "w", encoding="utf-8") as handle:
        handle.write('class_name Rr3Assets\nconst MAIN_MENU_BACKGROUND = "RR301:1026"\n')
    with open(os.path.join(directory, "screen.gd"), "w", encoding="utf-8") as handle:
        handle.write(screen_text)


@pytest.mark.parametrize("raw_id", ["RR301:1026", "OPENING:1", "SCOOPWHO:2", "LEVEL4:3", "HNDSPK1:4", "SNEAK3:5", "SOUNDFX:6"])
def test_rr3_raw_ids_outside_name_table_fail(tmp_path, raw_id):
    write_rr3_screen(str(tmp_path), f'extends Node\nfunc enter(stage) -> void:\n\tstage.set_background("{raw_id}")\n')
    result = run_validator(str(tmp_path))
    assert result.returncode == 1
    assert "raw resource id outside the game's name table" in result.stdout
    assert "rr3_assets.gd:" not in result.stdout


def test_rr3_class_names_need_the_prefix(tmp_path):
    write_rr3_screen(str(tmp_path), "class_name MenuScreen\nextends Node\n")
    result = run_validator(str(tmp_path))
    assert result.returncode == 1
    assert "needs the 'Rr3' prefix" in result.stdout
