import argparse
import json
import os
import re
import subprocess
import sys
import zipfile

FORBIDDEN_PREFIXES = ["airef/", "work/", "dist/", "portal/retail/"]
FORBIDDEN_EXTENSIONS = [".dll", ".exe", ".dat", ".iso", ".wav", ".ogg", ".oga", ".tlczip", ".z"]
BINARY_SIGNATURES = {
    "MZ executable": b"MZ",
    "NE executable": b"NE",
    "RIFF container": b"RIFF",
}
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
PNG_ALLOWED_PREFIXES = ["portal/icon", "portal/launcher_art/"]
WORD_PATTERN = re.compile(rb"[A-Za-z]+")
CVC_PATTERN = re.compile(rb"^[bcdfghjklmnpqrstvwxyz][aeiou][bcdfghjklmnpqrstvwxyz]$")
CVC_RUN_LIMIT = 200
TABLE_RUN_LIMIT = 5
TABLE_PACKS = [os.path.join("portal", "retail", "rr2.tlczip")]
TABLES_ENTRY = "data/tables.json"
TEXT_PACKS = [os.path.join("portal", "retail", "rr3.tlczip"), os.path.join("portal", "retail", "rrk.tlczip"), os.path.join("portal", "retail", "rrf.tlczip"), os.path.join("portal", "retail", "rrs.tlczip")]
TEXT_ENTRIES = ["data/texts.json", "data/phrases.json"]
UI_STRINGS_TABLE = "ui_strings"
AUTHORED_TABLE_FIELDS = {"rrf.tlczip": {"choice", "activity", "speaker"}}
TEXT_RUN_LIMIT = 8
RESOURCE_KEY_PATTERN = re.compile(r"^[A-Za-z0-9_]+:\d+$")


def run_git(arguments, repo_root):
    completed = subprocess.run(
        ["git"] + arguments,
        cwd=repo_root,
        check=True,
        capture_output=True,
    )
    return completed.stdout


def list_paths(repo_root, include_staged):
    paths = set(run_git(["ls-files", "-z"], repo_root).decode("utf-8").split("\0"))
    if include_staged:
        staged_output = run_git(
            ["diff", "--cached", "--name-only", "--diff-filter=d", "-z"], repo_root
        )
        paths.update(staged_output.decode("utf-8").split("\0"))
    paths.discard("")
    return sorted(paths)


def read_index_blobs(repo_root, paths):
    request = "".join(f":{path}\n" for path in paths).encode("utf-8")
    completed = subprocess.run(
        ["git", "cat-file", "--batch"],
        cwd=repo_root,
        input=request,
        check=True,
        capture_output=True,
    )
    output = completed.stdout
    blobs = {}
    offset = 0
    for path in paths:
        header_end = output.index(b"\n", offset)
        header = output[offset:header_end].split(b" ")
        offset = header_end + 1
        if header[-1] == b"missing":
            blobs[path] = None
            continue
        size = int(header[2])
        blobs[path] = output[offset : offset + size]
        offset += size + 1
    return blobs


def longest_cvc_run(content):
    longest = 0
    current = 0
    for match in WORD_PATTERN.finditer(content):
        if CVC_PATTERN.match(match.group(0)):
            current += 1
            longest = max(longest, current)
        else:
            current = 0
    return longest


def table_sequences(value):
    if isinstance(value, str):
        return [value] if value else []
    if isinstance(value, dict):
        value = list(value.values())
    if isinstance(value, list):
        collected = []
        for item in value:
            collected.extend(table_sequences(item))
        return collected
    return []


def table_runs_from_tables(tables):
    runs = set()
    for value in tables.values():
        entries = [entry.lower().encode("utf-8") for entry in table_sequences(value)]
        for start in range(len(entries) - TABLE_RUN_LIMIT + 1):
            runs.add(tuple(entries[start:start + TABLE_RUN_LIMIT]))
    return runs


def load_table_runs(pack_path):
    with zipfile.ZipFile(pack_path) as archive:
        tables = json.loads(archive.read(TABLES_ENTRY).decode("utf-8"))
    return table_runs_from_tables(tables)


def has_table_run(content, table_runs):
    if not table_runs:
        return False
    words = [match.group(0).lower() for match in WORD_PATTERN.finditer(content)]
    return any(tuple(words[start:start + TABLE_RUN_LIMIT]) in table_runs for start in range(len(words) - TABLE_RUN_LIMIT + 1))


def split_words(content):
    return [match.group(0).lower() for match in WORD_PATTERN.finditer(content)]


def string_words(value):
    return [word for entry in table_sequences(value) for word in split_words(entry.encode("utf-8"))]


def word_windows(words, length):
    return (tuple(words[start:start + length]) for start in range(len(words) - length + 1))


def entry_runs(value):
    runs = set()
    if isinstance(value, dict):
        value = list(value.values())
    if not isinstance(value, list):
        return runs
    entries = [(entry, split_words(entry.encode("utf-8"))) for entry in table_sequences(value)]
    entries = [(entry, words) for entry, words in entries if words]
    for start in range(len(entries) - TABLE_RUN_LIMIT + 1):
        window = entries[start:start + TABLE_RUN_LIMIT]
        if not all(RESOURCE_KEY_PATTERN.match(entry) for entry, _ in window):
            runs.add(tuple(word for _, words in window for word in words))
    return runs


def without_fields(value, field_names):
    if isinstance(value, dict):
        return {name: without_fields(item, field_names) for name, item in value.items() if name not in field_names}
    if isinstance(value, list):
        return [without_fields(item, field_names) for item in value]
    return value


def load_text_runs(pack_path):
    with zipfile.ZipFile(pack_path) as archive:
        tables = json.loads(archive.read(TABLES_ENTRY).decode("utf-8"))
        names = set(archive.namelist())
        documents = [json.loads(archive.read(entry).decode("utf-8")) for entry in TEXT_ENTRIES if entry in names]
    tables = without_fields(tables, AUTHORED_TABLE_FIELDS.get(os.path.basename(pack_path), set()))
    sources = [value for document in documents for value in document.values()]
    sources.extend(tables.get(UI_STRINGS_TABLE, {}).values())
    runs = set()
    for source in sources:
        runs.update(word_windows(string_words(source), TEXT_RUN_LIMIT))
    for name, value in tables.items():
        if name != UI_STRINGS_TABLE:
            runs |= entry_runs(value)
    return runs


def has_text_run(content, text_runs):
    if not text_runs:
        return False
    words = split_words(content)
    return any(window in text_runs for length in {len(run) for run in text_runs} for window in word_windows(words, length))


def check_path(path, content, table_runs=None, text_runs=None):
    problems = []
    for prefix in FORBIDDEN_PREFIXES:
        if path.startswith(prefix):
            problems.append(f"forbidden path prefix '{prefix}'")
    extension = os.path.splitext(path)[1].lower()
    if extension in FORBIDDEN_EXTENSIONS:
        problems.append(f"forbidden extension '{extension}'")
    if content is None:
        return problems
    for label, signature in BINARY_SIGNATURES.items():
        if content.startswith(signature):
            problems.append(f"starts with {label} signature")
    if content.startswith(PNG_SIGNATURE):
        if not any(path.startswith(prefix) for prefix in PNG_ALLOWED_PREFIXES):
            problems.append("PNG outside portal/icon* and portal/launcher_art/")
    run_length = longest_cvc_run(content)
    if run_length >= CVC_RUN_LIMIT:
        problems.append(f"run of {run_length} CVC words")
    if has_table_run(content, table_runs):
        problems.append(f"run of {TABLE_RUN_LIMIT} consecutive retail word or name table entries")
    if has_text_run(content, text_runs):
        problems.append("run of retail story, phrase, interface string or list table text")
    return problems


def main():
    parser = argparse.ArgumentParser(description="Fail if retail-derived content is tracked in git.")
    parser.add_argument("--staged", action="store_true", help="also check staged changes")
    arguments = parser.parse_args()
    repo_root = run_git(["rev-parse", "--show-toplevel"], os.getcwd()).decode("utf-8").strip()
    paths = list_paths(repo_root, arguments.staged)
    blobs = read_index_blobs(repo_root, paths)
    table_runs = set()
    for relative_pack in TABLE_PACKS:
        pack_path = os.path.join(repo_root, relative_pack)
        if os.path.isfile(pack_path):
            table_runs |= load_table_runs(pack_path)
        else:
            print(f"Note: {relative_pack} not built; skipping its word table check")
    text_runs = set()
    for relative_pack in TEXT_PACKS:
        pack_path = os.path.join(repo_root, relative_pack)
        if os.path.isfile(pack_path):
            text_runs |= load_text_runs(pack_path)
        else:
            print(f"Note: {relative_pack} not built; skipping its text check")
    total = len(paths)
    failures = []
    for index, path in enumerate(paths, start=1):
        if sys.stdout.isatty() or index == total or index % max(1, total // 10) == 0:
            print(f"Checking {index}/{total}: {path}")
        for problem in check_path(path, blobs[path], table_runs, text_runs):
            failures.append(f"{path}: {problem}")
    if failures:
        for failure in failures:
            print(f"ERROR: {failure}", file=sys.stderr)
        print(f"Clean-room check failed: {len(failures)} problem(s) in {total} files.", file=sys.stderr)
        return 1
    print(f"Clean-room check passed across {total} files.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
