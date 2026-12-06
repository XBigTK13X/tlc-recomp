import os
import re
import sys

SKIPPED_DIRECTORIES = {"retail", ".godot", "addons"}
SUITE_SUFFIX = "_tests.gd"
CONSTANT_LIST_LIMIT = 40
CLASS_NAME_PATTERN = re.compile(r"^class_name\s+(\w+)")
EXTENDS_PATTERN = re.compile(r"^\s*extends\s+(\S+)")
INNER_CLASS_PATTERN = re.compile(r"^class\s+(\w+)")
SIGNAL_PATTERN = re.compile(r"^\s*signal\s+(.+)$")
ENUM_PATTERN = re.compile(r"^\s*enum\s+(\w+)")
CONSTANT_PATTERN = re.compile(r"^\s*const\s+([A-Za-z]\w*)")
VARIABLE_PATTERN = re.compile(r"^\s*(?:@export\S*\s+|@onready\s+)*(?:static\s+)?var\s+([A-Za-z]\w*)\s*(:\s*[^=]+?)?\s*(?:=|$)")
FUNCTION_PATTERN = re.compile(r"^\s*(static\s+)?func\s+([A-Za-z]\w*)\s*\(")
TEST_FUNCTION_PATTERN = re.compile(r"^func\s+test_\w+")


class ScriptSummary:
    def __init__(self, path, line_count):
        self.path = path
        self.line_count = line_count
        self.class_name = ""
        self.extends = ""
        self.scopes = {"": empty_scope()}
        self.test_count = 0


def empty_scope():
    return {"extends": "", "signals": [], "enums": [], "constants": [], "variables": [], "functions": []}


def collect_scripts(portal_dir):
    paths = []
    for root, directories, files in os.walk(portal_dir):
        directories[:] = sorted(directory for directory in directories if directory not in SKIPPED_DIRECTORIES)
        for file_name in sorted(files):
            if file_name.endswith(".gd"):
                paths.append(os.path.join(root, file_name))
    return paths


def read_signature(lines, start_index):
    parts = []
    for index in range(start_index, len(lines)):
        stripped = lines[index].strip()
        parts.append(stripped)
        if stripped.endswith(":"):
            break
    signature = " ".join(parts).rstrip(":").strip()
    return re.sub(r"\(\s+", "(", re.sub(r"\s+\)", ")", signature))


def enum_text(lines, start_index):
    parts = []
    for index in range(start_index, len(lines)):
        parts.append(lines[index].strip())
        if "}" in lines[index]:
            break
    return re.sub(r"\s+", " ", " ".join(parts))


def summarize(path, relative_path):
    with open(path, "r", encoding="utf-8") as file_handle:
        lines = file_handle.read().split("\n")
    summary = ScriptSummary(relative_path, len(lines))
    scope_name = ""
    for index, line in enumerate(lines):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        indented = line[0] in "\t "
        if not indented:
            scope_name = ""
        inner = INNER_CLASS_PATTERN.match(line)
        if inner:
            scope_name = inner.group(1)
            summary.scopes[scope_name] = empty_scope()
            continue
        if indented and scope_name == "":
            continue
        depth = len(line) - len(line.lstrip("\t"))
        if scope_name and depth != 1:
            continue
        scope = summary.scopes[scope_name]
        class_match = CLASS_NAME_PATTERN.match(line)
        if class_match:
            summary.class_name = class_match.group(1)
            continue
        extends_match = EXTENDS_PATTERN.match(line)
        if extends_match:
            scope["extends"] = extends_match.group(1)
            continue
        if TEST_FUNCTION_PATTERN.match(line):
            summary.test_count += 1
        signal_match = SIGNAL_PATTERN.match(line)
        if signal_match:
            scope["signals"].append(signal_match.group(1).strip())
            continue
        if ENUM_PATTERN.match(line):
            scope["enums"].append(enum_text(lines, index))
            continue
        constant_match = CONSTANT_PATTERN.match(line)
        if constant_match:
            scope["constants"].append(constant_match.group(1))
            continue
        variable_match = VARIABLE_PATTERN.match(line)
        if variable_match:
            type_text = (variable_match.group(2) or "").replace(":", "").strip()
            scope["variables"].append(f"{variable_match.group(1)}: {type_text}" if type_text else variable_match.group(1))
            continue
        function_match = FUNCTION_PATTERN.match(line)
        if function_match:
            scope["functions"].append(read_signature(lines, index))
    summary.extends = summary.scopes[""]["extends"]
    return summary


def constant_lines(names):
    if len(names) <= CONSTANT_LIST_LIMIT:
        return [f"- const: {', '.join(names)}"]
    groups = {}
    for name in names:
        groups.setdefault(name.split("_", 1)[0], []).append(name)
    lines = [f"- const ({len(names)}; grep `^const <PREFIX>_` in the file for the full list): " + ", ".join(f"{prefix} {len(members)}" for prefix, members in groups.items())]
    return lines


def scope_lines(scope):
    lines = []
    if scope["signals"]:
        lines.append(f"- signal: {'; '.join(scope['signals'])}")
    for enum in scope["enums"]:
        lines.append(f"- {enum}")
    if scope["constants"]:
        lines.extend(constant_lines(scope["constants"]))
    if scope["variables"]:
        lines.append(f"- var: {', '.join(scope['variables'])}")
    for function in scope["functions"]:
        lines.append(f"- `{function}`")
    return lines


def render(summaries):
    lines = [
        "# Portal API Digest",
        "",
        "Generated by `tools/api_digest.py`. Public members only (names starting with `_` are left out); constant values are",
        "left out, so grep the file for a value. Test suites are listed by name and test count only.",
        "",
    ]
    suites = []
    current_directory = None
    for summary in summaries:
        if summary.path.endswith(SUITE_SUFFIX):
            suites.append(summary)
            continue
        directory = os.path.dirname(summary.path)
        if directory != current_directory:
            current_directory = directory
            lines.extend([f"## {directory}", ""])
        heading = f"### {os.path.basename(summary.path)} ({summary.line_count} lines)"
        identity = " ".join(part for part in (f"class_name {summary.class_name}" if summary.class_name else "", f"extends {summary.extends}" if summary.extends else "") if part)
        lines.append(heading)
        if identity:
            lines.append(identity)
        lines.extend(scope_lines(summary.scopes[""]))
        for scope_name, scope in summary.scopes.items():
            if scope_name:
                lines.append(f"- class {scope_name}" + (f" extends {scope['extends']}" if scope["extends"] else ""))
                lines.extend("  " + line for line in scope_lines(scope))
        lines.append("")
    if suites:
        lines.extend(["## Test Suites", ""])
        for summary in suites:
            lines.append(f"- {summary.path} ({summary.line_count} lines, {summary.test_count} tests)")
        lines.append("")
    return "\n".join(lines)


def main(arguments):
    if len(arguments) < 2:
        print("usage: python tools/api_digest.py <portal_dir> <output_path> [path_prefix ...]", file=sys.stderr)
        return 2
    portal_dir, output_path = arguments[0], arguments[1]
    prefixes = arguments[2:]
    if not os.path.isdir(portal_dir):
        print(f"{portal_dir}: directory not found", file=sys.stderr)
        return 2
    paths = [path for path in collect_scripts(portal_dir) if not prefixes or os.path.relpath(path, portal_dir).startswith(tuple(prefixes))]
    summaries = []
    for position, path in enumerate(paths, start=1):
        print(f"scripts {position}/{len(paths)}", end="\r" if sys.stdout.isatty() else "\n", flush=True)
        summaries.append(summarize(path, os.path.relpath(path, portal_dir)))
    text = render(summaries)
    output_directory = os.path.dirname(os.path.abspath(output_path))
    os.makedirs(output_directory, exist_ok=True)
    with open(output_path, "w", encoding="utf-8") as file_handle:
        file_handle.write(text)
    print(f"\nwrote {output_path} ({len(text)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
