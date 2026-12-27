import importlib.util
import os

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RUNNER_PATH = os.path.join(REPO_ROOT, "portal", "testing", "run_tests.py")


def load_runner():
    specification = importlib.util.spec_from_file_location("godot_runner", RUNNER_PATH)
    runner = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(runner)
    return runner


def test_script_errors_count_as_failures():
    output = "\n".join(
        [
            "PASS: first",
            "SCRIPT ERROR: Invalid access to property",
            "          at: _test_exits (res://testing/suites/example_tests.gd:1)",
            "PASS: second",
            "PASSED: 5",
            "Headless suite finished with 0 failure(s).",
        ]
    )
    passed_count, failures, suite_finished = load_runner().parse_test_output(output)
    assert passed_count == 7
    assert suite_finished
    assert failures == [
        ("FAIL: SCRIPT ERROR: Invalid access to property", ["at: _test_exits (res://testing/suites/example_tests.gd:1)"])
    ]
