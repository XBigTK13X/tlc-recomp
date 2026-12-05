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
