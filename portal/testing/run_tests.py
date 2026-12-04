import os
import subprocess
import sys
import tempfile


def parse_test_output(output_text):
    passed_count = 0
    failures = []
    pending_logs = []
    suite_finished = False
    for raw_line in output_text.splitlines():
        line_text = raw_line.rstrip("\r")
        if line_text.startswith("PASS: "):
            passed_count += 1
            pending_logs = []
        elif line_text.startswith("FAIL: "):
            failures.append((line_text, pending_logs))
            pending_logs = []
        elif line_text.startswith("Headless suite finished with ") or line_text.startswith("Render suite finished with "):
            suite_finished = True
        elif line_text.strip():
            pending_logs.append(line_text)
    return passed_count, failures, suite_finished


def build_fixture_registry(repo_root, output_directory):
    result = subprocess.run(
        [sys.executable, "-m", "pipeline.tests.fixture_pack", output_directory],
        cwd=repo_root,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        print(result.stdout, file=sys.stderr)
        raise RuntimeError("fixture pack build failed")
    return os.path.join(output_directory, "registry.json")


def run_godot_tests(project_root, scratch_root):
    os.makedirs(scratch_root, exist_ok=True)
    repo_root = os.path.dirname(project_root)
    with tempfile.TemporaryDirectory(prefix="portal-tests-", dir=scratch_root) as data_directory:
        registry_path = build_fixture_registry(repo_root, os.path.join(data_directory, "fixture"))
        command = [
            "godot",
            "--headless",
            "--path",
            project_root,
            "testing/RunTests.tscn",
            "--",
            f"--fixture-registry={registry_path}",
            f"--catalog-directory={os.path.join(repo_root, 'work', 'catalog')}",
        ]
        environment = os.environ.copy()
        environment["XDG_DATA_HOME"] = data_directory
        return subprocess.run(
            command,
            cwd=project_root,
            env=environment,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
        )


def has_display():
    return bool(os.environ.get("DISPLAY")) or bool(os.environ.get("WAYLAND_DISPLAY"))


def run_render_tests(project_root):
    command = [
        "godot",
        "--path",
        project_root,
        "--windowed",
        "--resolution",
        "512x384",
        "testing/RenderTests.tscn",
    ]
    return subprocess.run(
        command,
        cwd=project_root,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )


def main():
    project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    scratch_root = os.path.join(os.path.dirname(project_root), "work", "scratch")
    result = run_godot_tests(project_root, scratch_root)
    passed_count, failures, suite_finished = parse_test_output(result.stdout)
    if suite_finished and "--no-render" not in sys.argv:
        if has_display():
            render_result = run_render_tests(project_root)
            render_passed, render_failures, render_finished = parse_test_output(render_result.stdout)
            if not render_finished:
                render_failures.append(("FAIL: render suite did not complete", render_result.stdout.splitlines()[-20:]))
            passed_count += render_passed
            failures.extend(render_failures)
            print(f"render suite: {render_passed} passed, {len(render_failures)} failed")
        else:
            print("render suite skipped: no display")
    total_count = passed_count + len(failures)
    if total_count == 0 or not suite_finished:
        print(f"{passed_count}/{total_count} tests passed (test runner did not complete)")
        print(result.stdout, file=sys.stderr)
        return result.returncode if result.returncode != 0 else 1
    print(f"{passed_count}/{total_count} tests passed")
    if failures:
        for failure_line, context_logs in failures:
            print(failure_line, file=sys.stderr)
            for log_line in context_logs:
                print(f"  {log_line}", file=sys.stderr)
        return 1
    if result.returncode != 0:
        print(result.stdout, file=sys.stderr)
        return result.returncode
    return 0


if __name__ == "__main__":
    sys.exit(main())
