import os
import re
import sys

PORTAL_DIRECTORY = "portal"
PYTHON_DIRECTORIES = ["pipeline", "tools", os.path.join("portal", "testing")]
SKIPPED_DIRECTORY_NAMES = {".godot", "retail", "__pycache__", ".venv"}
FORBIDDEN_REFERENCES = ["airef/", "work/"]
NAME_TABLE_PATTERN = re.compile(r"^portal/game/[a-z0-9_]+/[a-z0-9_]+_assets\.gd$")
RR1_CONTAINERS = ["RR1_256", "RR1_SND", "MATCH256", "MATCH", "SORT256", "SORT", "LABEL256", "LABEL", "TRAIN256", "TRAIN", "POPUP256", "POPUP", "FONT"]
RR2_CONTAINERS = [
    "RR2_256",
    "RR2_SND",
    "TITLESND",
    "RR2DLL",
    "RR2SOUND",
    "SIGNIN",
    "MAINMENU",
    "RR2POP",
    "POPRR2",
    "WM",
    "WMSOUND1",
    "WMSOUND2",
    "VP",
    "VPSOUND",
    "MATCHSFX",
    "MATCHSND",
    "DANCE",
    "DANCESFX",
    "DANCESND",
]
RR3_CONTAINERS = [f"RR30{number}" for number in range(8)] + [
    "OPENING",
    "SCOOPWHO",
    "SOUNDFX",
] + [f"LEVEL{number}" for number in range(1, 5)] + [f"HNDSPK{number}" for number in range(1, 5)] + [f"SNEAK{number}" for number in range(1, 4)]
RRK_CONTAINERS = [f"Path{number}{letter}" for number in range(1, 6) for letter in "ABCDE"] + [
    "path5d",
    "Closing",
    "Intro",
    "BirdRide",
    "JukeBox",
    "Progress",
    "Common",
    "Items",
    "P2DCut",
    "Practice",
    "mainmenu",
    "signin",
]
RRF_CONTAINERS = ["EDATA_HD", "EDATA_CD", "HD", "CD"]
RRS_CONTAINERS = [
    "BEZEL",
    "BEZSPCH",
    "DUNSPCH",
    "EMAIL",
    "EMSPCH",
    "JOURNAL",
    "JPICSPCH",
    "LAANTE",
    "LLSPCH",
    "MMIRROR",
    "PROGRESS",
    "RUNWAY",
    "RUNWAYSP",
    "RWANTE",
    "RWMUSIC",
    "SAMANIM",
    "SAMSPCH",
    "SAMSWSP",
    "SCANTE",
    "SCIENCE",
    "SCSPCH",
    "SIGNIN",
    "SKLWAYSP",
    "SWANTE",
    "SWDATA",
    "SWMUSIC",
    "TURRET",
    "WORLD",
] + [f"SW{number:02d}" for number in range(1, 31)]
RESOURCE_CONTAINERS = sorted(set(RR1_CONTAINERS + RR2_CONTAINERS + RR3_CONTAINERS + RRK_CONTAINERS + RRF_CONTAINERS + RRS_CONTAINERS), key=lambda name: (-len(name), name))
RAW_RESOURCE_ID_PATTERN = re.compile(r"\b(" + "|".join(RESOURCE_CONTAINERS) + r"):\d+")
GDSCRIPT_SINGLE_CHARACTER_PATTERNS = [
    ("variable", re.compile(r"\b(?:var|const)\s+([A-Za-z_])\b")),
    ("loop index", re.compile(r"\bfor\s+([A-Za-z_])\s+in\b")),
    ("parameter", re.compile(r"\bfunc\s+\w+\s*\(([^)]*)\)")),
    ("lambda parameter", re.compile(r"\bfunc\s*\(([^)]*)\)")),
]
PYTHON_SINGLE_CHARACTER_PATTERNS = [
    ("variable", re.compile(r"^\s*([A-Za-z_])\s*(?::[^=]+)?=(?!=)")),
    ("loop index", re.compile(r"\bfor\s+([A-Za-z_])\s*(?:,|\bin\b)")),
    ("loop index", re.compile(r"\bfor\s+\w+\s*,\s*([A-Za-z_])\s+in\b")),
    ("parameter", re.compile(r"\bdef\s+\w+\s*\(([^)]*)\)")),
    ("lambda parameter", re.compile(r"\blambda\s+([^:]*):")),
    ("exception name", re.compile(r"\bexcept\b[^:]*\bas\s+([A-Za-z_])\s*:")),
    ("context name", re.compile(r"\bwith\b[^:]*\bas\s+([A-Za-z_])\s*:")),
]
GAME_SCRIPT_PATTERN = re.compile(r"^portal/game/[a-z0-9_]+/.+\.gd$")
RESOURCE_FUNCTION_NAMES = [
    "create_actor",
    "set_background",
    "set_palette",
    "sheet",
    "sound",
    "font",
    "say",
    "attach_sound",
    "resource_key",
    "background_texture",
    "background_image",
    "palette_texture",
    "palette_bytes",
    "create_text_label",
]
BARE_RESOURCE_ID_PATTERN = re.compile(
    r"\b(?:" + "|".join(RESOURCE_FUNCTION_NAMES) + r")\s*\(\s*\d{3,5}(?![\w.])"
    r"|\bresource_key\s*\([^,()]*,\s*\d{3,5}(?![\w.])"
    r"|\bstr\s*\(\s*\d{3,5}\s*\)"
)
TRACK_LITERAL_PATTERN = re.compile(r"\b(?:play|show_still)\s*\(\s*-?\d+\s*\)")
CALLBACK_COMPARISON_PATTERN = re.compile(r"(?:==|!=|<=|>=|<|>)\s*-\d{3,}|-\d{3,}\s*(?:==|!=|<=|>=|<|>)")
CALLBACK_MATCH_ARM_PATTERN = re.compile(r"^\s*-\d{3,}\s*(?:,\s*-?\d+\s*)*:")
CLASS_NAME_PATTERN = re.compile(r"^\s*class_name\s+(\w+)")
CLASS_NAME_PREFIXES = {"portal/game/rr3/": "Rr3", "portal/game/rrk/": "Rrk", "portal/game/rrf/": "Rrf", "portal/game/rrs/": "Rrs"}
STRING_LITERAL_PATTERN = re.compile(r"\"\"\".*?\"\"\"|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'")


def check_class_prefix(relative_path, line_number, code_text):
    for directory, prefix in CLASS_NAME_PREFIXES.items():
        match = CLASS_NAME_PATTERN.match(code_text)
        if match and relative_path.replace(os.sep, "/").startswith(directory) and not match.group(1).startswith(prefix):
            return [f"{relative_path}:{line_number}: class_name '{match.group(1)}' needs the '{prefix}' prefix"]
    return []


def walk_files(repo_root, directory, extensions):
    collected = []
    start = os.path.join(repo_root, directory)
    if not os.path.isdir(start):
        return collected
    for current_root, directory_names, file_names in os.walk(start):
        directory_names[:] = sorted(name for name in directory_names if name not in SKIPPED_DIRECTORY_NAMES)
        for file_name in sorted(file_names):
            if file_name.endswith(extensions):
                collected.append(os.path.relpath(os.path.join(current_root, file_name), repo_root))
    return collected


def strip_strings(line_text):
    return STRING_LITERAL_PATTERN.sub('""', line_text)


def single_character_names(match_text):
    names = []
    for part in match_text.split(","):
        name = part.strip().split(":")[0].split("=")[0].strip().lstrip("*")
        if len(name) == 1 and name.isalpha():
            names.append(name)
    return names


def check_single_characters(relative_path, line_number, code_text, patterns):
    errors = []
    for label, pattern in patterns:
        for match in pattern.finditer(code_text):
            for name in single_character_names(match.group(1)):
                errors.append(f"{relative_path}:{line_number}: single-character {label} '{name}'")
    return errors


def check_game_script_line(relative_path, line_number, code_text):
    errors = []
    if BARE_RESOURCE_ID_PATTERN.search(code_text):
        errors.append(f"{relative_path}:{line_number}: bare resource id literal passed to a loader")
    if TRACK_LITERAL_PATTERN.search(code_text):
        errors.append(f"{relative_path}:{line_number}: numeric track index literal")
    if CALLBACK_COMPARISON_PATTERN.search(code_text) or CALLBACK_MATCH_ARM_PATTERN.search(code_text):
        errors.append(f"{relative_path}:{line_number}: numeric callback code comparison")
    return errors


def check_gdscript(repo_root, relative_path):
    errors = []
    normalized_path = relative_path.replace(os.sep, "/")
    is_name_table = NAME_TABLE_PATTERN.match(normalized_path) is not None
    is_game_script = GAME_SCRIPT_PATTERN.match(normalized_path) is not None and not is_name_table
    in_multiline_string = False
    with open(os.path.join(repo_root, relative_path), "r", encoding="utf-8") as handle:
        lines = handle.readlines()
    for line_number, line_text in enumerate(lines, start=1):
        if line_text.count('"""') % 2 == 1:
            in_multiline_string = not in_multiline_string
            continue
        if in_multiline_string:
            continue
        code_text = strip_strings(line_text)
        if "#" in code_text:
            errors.append(f"{relative_path}:{line_number}: comment in GDScript")
        if not is_name_table and RAW_RESOURCE_ID_PATTERN.search(line_text):
            errors.append(f"{relative_path}:{line_number}: raw resource id outside the game's name table")
        errors.extend(check_class_prefix(relative_path, line_number, code_text))
        if is_game_script:
            errors.extend(check_game_script_line(relative_path, line_number, code_text))
        for forbidden in FORBIDDEN_REFERENCES:
            if forbidden in line_text:
                errors.append(f"{relative_path}:{line_number}: forbidden path reference '{forbidden}'")
        errors.extend(check_single_characters(relative_path, line_number, code_text, GDSCRIPT_SINGLE_CHARACTER_PATTERNS))
    return errors


def check_portal_text(repo_root, relative_path):
    errors = []
    with open(os.path.join(repo_root, relative_path), "r", encoding="utf-8") as handle:
        lines = handle.readlines()
    for line_number, line_text in enumerate(lines, start=1):
        if RAW_RESOURCE_ID_PATTERN.search(line_text):
            errors.append(f"{relative_path}:{line_number}: raw resource id outside the game's name table")
        for forbidden in FORBIDDEN_REFERENCES:
            if forbidden in line_text:
                errors.append(f"{relative_path}:{line_number}: forbidden path reference '{forbidden}'")
    return errors


def check_python(repo_root, relative_path):
    errors = []
    with open(os.path.join(repo_root, relative_path), "r", encoding="utf-8") as handle:
        lines = handle.readlines()
    for line_number, line_text in enumerate(lines, start=1):
        code_text = strip_strings(line_text)
        errors.extend(check_single_characters(relative_path, line_number, code_text, PYTHON_SINGLE_CHARACTER_PATTERNS))
    return errors


def collect_checks(repo_root):
    checks = []
    for relative_path in walk_files(repo_root, PORTAL_DIRECTORY, (".gd",)):
        checks.append((relative_path, check_gdscript))
    for relative_path in walk_files(repo_root, PORTAL_DIRECTORY, (".tscn", ".tres", ".godot", ".cfg", ".template", ".json")):
        checks.append((relative_path, check_portal_text))
    for directory in PYTHON_DIRECTORIES:
        for relative_path in walk_files(repo_root, directory, (".py",)):
            checks.append((relative_path, check_python))
    return sorted(set(checks))


def main():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    if len(sys.argv) > 1:
        repo_root = os.path.abspath(sys.argv[1])
    checks = collect_checks(repo_root)
    total = len(checks)
    all_errors = []
    for index, (relative_path, check) in enumerate(checks, start=1):
        if sys.stdout.isatty() or index == total or index % max(1, total // 10) == 0:
            print(f"Checking {index}/{total}: {relative_path}")
        all_errors.extend(check(repo_root, relative_path))
    if all_errors:
        for error in all_errors:
            print(f"ERROR: {error}", file=sys.stderr)
        print(f"Validation failed: {len(all_errors)} problem(s) in {total} files.", file=sys.stderr)
        return 1
    print(f"Validation passed across {total} files.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
