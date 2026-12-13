import os
import subprocess
import sys
import tempfile
import threading
import time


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
        elif line_text.startswith("SKIP: ") or line_text.startswith("TIME: "):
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


GODOT_TIMEOUT_SECONDS = 900
STALL_SECONDS = 60
FATAL_MARKERS = ("SCRIPT ERROR: Parse Error", "SCRIPT ERROR: Compile Error", "Failed to load script")


def run_godot(command, project_root, environment):
    process = subprocess.Popen(
        command,
        cwd=project_root,
        env=environment,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    lines = []
    reason = []
    last_output = [time.monotonic()]
    started = time.monotonic()

    def read_output():
        for raw_line in process.stdout:
            lines.append(raw_line)
            last_output[0] = time.monotonic()
            if raw_line.startswith(FATAL_MARKERS):
                reason.append("FAIL: godot reported a script error: " + raw_line.strip())
                process.kill()
                return

    reader = threading.Thread(target=read_output, daemon=True)
    reader.start()
    while process.poll() is None:
        now = time.monotonic()
        if now - last_output[0] > STALL_SECONDS:
            reason.append(f"FAIL: godot printed nothing for {STALL_SECONDS} s (stuck await?)")
            process.kill()
        elif now - started > GODOT_TIMEOUT_SECONDS:
            reason.append(f"FAIL: godot did not finish within {GODOT_TIMEOUT_SECONDS} s")
            process.kill()
        time.sleep(0.5)
    reader.join(timeout=5)
    output = "".join(lines) + "".join(line + "\n" for line in reason)
    return subprocess.CompletedProcess(command, 124 if reason else process.returncode, stdout=output)


def import_project(project_root):
    result = run_godot(["godot", "--headless", "--path", project_root, "--import"], project_root, os.environ.copy())
    if result.returncode != 0:
        print(result.stdout, file=sys.stderr)
        raise RuntimeError("godot project import failed")


FILTER_PREFIXES = ("--only=", "--routes=")
FORWARDED_PREFIXES = FILTER_PREFIXES + ("--lifecycle",)
SLOWEST_SHOWN = 10


def forwarded_arguments():
    return [argument for argument in sys.argv[1:] if argument.startswith(FORWARDED_PREFIXES)]


def is_filtered():
    return any(argument.startswith(FILTER_PREFIXES) for argument in sys.argv[1:])


def parse_times(output_text):
    times = []
    for raw_line in output_text.splitlines():
        if raw_line.startswith("TIME: "):
            milliseconds, suite_name = raw_line.split()[1:3]
            times.append((int(milliseconds), suite_name))
    return sorted(times, reverse=True)


def run_godot_tests(project_root, scratch_root):
    os.makedirs(scratch_root, exist_ok=True)
    import_project(project_root)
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
            f"--catalog-directory={catalog_directory(project_root)}",
            *forwarded_arguments(),
        ]
        environment = os.environ.copy()
        environment["XDG_DATA_HOME"] = data_directory
        return run_godot(command, project_root, environment)


def has_display():
    return bool(os.environ.get("DISPLAY")) or bool(os.environ.get("WAYLAND_DISPLAY"))


def parse_skips(output_text):
    return [raw_line.rstrip("\r") for raw_line in output_text.splitlines() if raw_line.startswith("SKIP: ")]


def catalog_directory(project_root):
    return os.path.join(os.path.dirname(project_root), "work", "catalog")


def run_render_tests(project_root):
    command = [
        "godot",
        "--path",
        project_root,
        "--windowed",
        "--resolution",
        "512x384",
        "testing/RenderTests.tscn",
        "--",
        f"--catalog-directory={catalog_directory(project_root)}",
    ]
    return run_godot(command, project_root, os.environ.copy())


def main():
    project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    scratch_root = os.path.join(os.path.dirname(project_root), "work", "scratch")
    result = run_godot_tests(project_root, scratch_root)
    passed_count, failures, suite_finished = parse_test_output(result.stdout)
    skips = parse_skips(result.stdout)
    if "--times" in sys.argv:
        for milliseconds, suite_name in parse_times(result.stdout)[:SLOWEST_SHOWN]:
            print(f"{milliseconds / 1000:7.1f} s  {suite_name}")
    if suite_finished and "--no-render" not in sys.argv and not is_filtered():
        if has_display():
            render_result = run_render_tests(project_root)
            render_passed, render_failures, render_finished = parse_test_output(render_result.stdout)
            if not render_finished:
                render_failures.append(("FAIL: render suite did not complete", render_result.stdout.splitlines()[-20:]))
            passed_count += render_passed
            failures.extend(render_failures)
            skips.extend(parse_skips(render_result.stdout))
            print(f"render suite: {render_passed} passed, {len(render_failures)} failed")
        else:
            print("render suite skipped: no display")
    total_count = passed_count + len(failures)
    if total_count == 0 or not suite_finished:
        print(f"{passed_count}/{total_count} tests passed (test runner did not complete)")
        print(result.stdout, file=sys.stderr)
        return result.returncode if result.returncode != 0 else 1
    for skip_line in skips:
        print(skip_line)
    print(f"{passed_count}/{total_count} tests passed, {len(skips)} skipped")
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
