import hashlib
import json
import os
import platform
import shutil
import subprocess

STAMP_EXTENSION = ".stamp"
PIPELINE_DIRECTORY = os.path.dirname(os.path.abspath(__file__))
SHARED_CODE = ("tlc",)
LOCK_FILE = os.path.join(os.path.dirname(PIPELINE_DIRECTORY), "uv.lock")
CHANGE_LABELS = {
    "retail": "retail files changed",
    "code": "extraction code changed",
    "options": "soundfont or font changed",
    "tools": "tool versions changed",
    "pack": "pack file changed",
}


def stamp_path(pack_path):
    return os.path.splitext(pack_path)[0] + STAMP_EXTENSION


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True).encode("utf-8")).hexdigest()


def file_state(path):
    if not os.path.isfile(path):
        return None
    status = os.stat(path)
    return [status.st_size, status.st_mtime_ns]


def files_under(directory):
    paths = []
    for parent, directory_names, file_names in os.walk(directory, followlinks=True):
        directory_names[:] = sorted(name for name in directory_names if name != "__pycache__")
        paths.extend(os.path.join(parent, name) for name in sorted(file_names))
    return paths


def retail_state(retail_path):
    paths = files_under(retail_path) if os.path.isdir(retail_path) else [retail_path]
    return [retail_path, [[os.path.relpath(path, retail_path), file_state(path)] for path in paths]]


def content_hash(path):
    with open(path, "rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()


def code_state(game_id, pipeline_directory):
    directories = [os.path.join(pipeline_directory, name) for name in SHARED_CODE]
    directories.append(os.path.join(pipeline_directory, "games", game_id))
    return [
        [os.path.relpath(path, pipeline_directory), content_hash(path)]
        for directory in directories
        for path in files_under(directory)
        if path.endswith(".py")
    ]


def tool_version(binary_name, version_argument):
    binary = shutil.which(binary_name)
    if binary is None:
        return "missing"
    result = subprocess.run([binary, version_argument], capture_output=True, text=True, check=False)
    return result.stdout


def tool_state(uses_soundfont):
    state = {
        "python": platform.python_version(),
        "packages": content_hash(LOCK_FILE) if os.path.isfile(LOCK_FILE) else "",
        "ffmpeg": tool_version("ffmpeg", "-version"),
    }
    if uses_soundfont:
        state["fluidsynth"] = tool_version("fluidsynth", "--version")
    return state


def input_stamp(entry, pipeline_directory=PIPELINE_DIRECTORY):
    option_paths = [entry.soundfont_path, entry.font_path]
    return {
        "retail": digest(retail_state(entry.retail_path)),
        "code": digest(code_state(entry.game_id, pipeline_directory)),
        "options": digest([[path, file_state(path)] for path in option_paths]),
        "tools": digest(tool_state(entry.soundfont_path != "")),
    }


def read_stamp(pack_path):
    try:
        with open(stamp_path(pack_path), encoding="utf-8") as handle:
            stamp = json.load(handle)
    except (OSError, ValueError):
        return None
    return stamp if isinstance(stamp, dict) else None


def write_stamp(pack_path, inputs):
    with open(stamp_path(pack_path), "w", encoding="utf-8") as handle:
        json.dump({**inputs, "pack": file_state(pack_path)}, handle, indent=2)
        handle.write("\n")


def rebuild_reasons(pack_path, inputs):
    if not os.path.isfile(pack_path):
        return ["no pack yet"]
    stamp = read_stamp(pack_path)
    if stamp is None:
        return ["no build stamp"]
    current = {**inputs, "pack": file_state(pack_path)}
    return [label for key, label in CHANGE_LABELS.items() if stamp.get(key) != current[key]]
