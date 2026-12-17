import json
import os
import re
import sys
from dataclasses import dataclass

BUILD_CONFIG_NAME = "build.json"
EXAMPLE_CONFIG_NAME = "example-build.json"
TOP_LEVEL_KEYS = {"games"}
ENTRY_KEYS = {"game_id", "title", "enabled", "retail_path"}
OPTIONAL_ENTRY_KEYS = {"soundfont_path", "font_path"}
GAME_ID_PATTERN = re.compile(r"^[a-z0-9_]+$")


class BuildConfigError(ValueError):
    pass


@dataclass(frozen=True)
class BuildEntry:
    game_id: str
    title: str
    enabled: bool
    retail_path: str
    soundfont_path: str = ""
    font_path: str = ""


def resolve_retail_path(repo_root, path_text):
    if path_text == "":
        return ""
    expanded = os.path.expanduser(path_text)
    if os.path.isabs(expanded):
        return os.path.normpath(expanded)
    return os.path.normpath(os.path.join(repo_root, expanded))


def load_document(path):
    if not os.path.isfile(path):
        raise BuildConfigError(
            f"{path}: missing. Copy {EXAMPLE_CONFIG_NAME} to {BUILD_CONFIG_NAME} and set the retail paths you own."
        )
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    try:
        return json.loads(text)
    except json.JSONDecodeError as error:
        raise BuildConfigError(f"{path}:{error.lineno}:{error.colno}: {error.msg}") from error


def require_keys(path, location, value, expected_keys, optional_keys=frozenset()):
    if not isinstance(value, dict):
        raise BuildConfigError(f"{path}: {location} must be an object")
    missing = sorted(expected_keys - set(value))
    unknown = sorted(set(value) - expected_keys - optional_keys)
    if missing:
        raise BuildConfigError(f"{path}: {location} is missing {', '.join(missing)}")
    if unknown:
        raise BuildConfigError(f"{path}: {location} has unknown keys {', '.join(unknown)}")


def parse_entry(path, repo_root, index, raw_entry):
    location = f"games[{index}]"
    require_keys(path, location, raw_entry, ENTRY_KEYS, OPTIONAL_ENTRY_KEYS)
    for key in ["game_id", "title", "retail_path"]:
        if not isinstance(raw_entry[key], str):
            raise BuildConfigError(f"{path}: {location}.{key} must be a string")
    if not GAME_ID_PATTERN.match(raw_entry["game_id"]):
        raise BuildConfigError(f"{path}: {location}.game_id must match {GAME_ID_PATTERN.pattern}: '{raw_entry['game_id']}'")
    if raw_entry["title"].strip() == "":
        raise BuildConfigError(f"{path}: {location}.title is empty")
    if not isinstance(raw_entry["enabled"], bool):
        raise BuildConfigError(f"{path}: {location}.enabled must be true or false")
    soundfont_path = raw_entry.get("soundfont_path", "")
    if not isinstance(soundfont_path, str):
        raise BuildConfigError(f"{path}: {location}.soundfont_path must be a string")
    font_path = raw_entry.get("font_path", "")
    if not isinstance(font_path, str):
        raise BuildConfigError(f"{path}: {location}.font_path must be a string")
    return BuildEntry(
        game_id=raw_entry["game_id"],
        title=raw_entry["title"],
        enabled=raw_entry["enabled"],
        retail_path=resolve_retail_path(repo_root, raw_entry["retail_path"].strip()),
        soundfont_path=resolve_retail_path(repo_root, soundfont_path.strip()),
        font_path=resolve_retail_path(repo_root, font_path.strip()),
    )


def parse(path, repo_root=None):
    if repo_root is None:
        repo_root = os.path.dirname(os.path.abspath(path))
    document = load_document(path)
    require_keys(path, "top level", document, TOP_LEVEL_KEYS)
    if not isinstance(document["games"], list):
        raise BuildConfigError(f"{path}: games must be a list")
    entries = []
    seen_indexes = {}
    for index, raw_entry in enumerate(document["games"]):
        entry = parse_entry(path, repo_root, index, raw_entry)
        if entry.game_id in seen_indexes:
            raise BuildConfigError(
                f"{path}: games[{index}] repeats game_id {entry.game_id} from games[{seen_indexes[entry.game_id]}]"
            )
        seen_indexes[entry.game_id] = index
        entries.append(entry)
    return entries


def enabled_entries(entries):
    return [entry for entry in entries if entry.enabled]


def main(arguments):
    if len(arguments) != 1:
        print("usage: python -m pipeline.build_config <build_json_path>", file=sys.stderr)
        return 2
    try:
        entries = parse(arguments[0])
    except BuildConfigError as error:
        print(error, file=sys.stderr)
        return 1
    for entry in entries:
        state = "enabled" if entry.enabled else "disabled"
        print(f"{entry.game_id}\t{state}\t{entry.title}\t{entry.retail_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
