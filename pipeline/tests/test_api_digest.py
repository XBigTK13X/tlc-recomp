import os
import subprocess
import sys

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DIGEST_TOOL = os.path.join(REPO_ROOT, "tools", "api_digest.py")

SCRIPT = """class_name SampleThing
extends Node

signal finished(code: int)

enum Mode {
	IDLE = 0,
	BUSY = 1,
}

const LIMIT = 4
const _HIDDEN = 2

@export var speed: float = 1.0
var _secret = 0

class Helper:
	extends RefCounted

	var done = false

	func release() -> void:
		done = true

static func create(first_value: int,
		second_value: String) -> SampleThing:
	return null

func run() -> void:
	pass

func _private_step() -> void:
	pass
"""

SUITE = """extends RefCounted

func test_one() -> void:
	pass

func test_two() -> void:
	pass
"""


def run_digest(portal_dir, output_path, prefixes):
    return subprocess.run(
        [sys.executable, DIGEST_TOOL, portal_dir, output_path] + prefixes,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        check=False,
    )


def write_portal(root):
    portal_dir = os.path.join(root, "portal")
    for relative_path, text in (("engine/sample_thing.gd", SCRIPT), ("testing/suites/sample_tests.gd", SUITE), ("retail/ignored.gd", SCRIPT)):
        path = os.path.join(portal_dir, relative_path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as file_handle:
            file_handle.write(text)
    return portal_dir


def test_digest_lists_public_members_only(tmp_path):
    portal_dir = write_portal(str(tmp_path))
    output_path = os.path.join(str(tmp_path), "digest.md")
    result = run_digest(portal_dir, output_path, [])
    assert result.returncode == 0, result.stdout
    with open(output_path, "r", encoding="utf-8") as file_handle:
        text = file_handle.read()
    assert "class_name SampleThing extends Node" in text
    assert "- signal: finished(code: int)" in text
    assert "- enum Mode { IDLE = 0, BUSY = 1, }" in text
    assert "- const: LIMIT" in text
    assert "_HIDDEN" not in text
    assert "speed: float" in text
    assert "_secret" not in text
    assert "`static func create(first_value: int, second_value: String) -> SampleThing`" in text
    assert "`func run() -> void`" in text
    assert "_private_step" not in text
    assert "- class Helper extends RefCounted" in text
    assert "  - `func release() -> void`" in text
    assert "testing/suites/sample_tests.gd (8 lines, 2 tests)" in text
    assert "retail" not in text


def test_digest_prefix_filter(tmp_path):
    portal_dir = write_portal(str(tmp_path))
    output_path = os.path.join(str(tmp_path), "digest.md")
    result = run_digest(portal_dir, output_path, ["testing/"])
    assert result.returncode == 0, result.stdout
    with open(output_path, "r", encoding="utf-8") as file_handle:
        text = file_handle.read()
    assert "SampleThing" not in text
    assert "sample_tests.gd" in text
