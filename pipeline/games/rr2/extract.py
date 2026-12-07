import os

from pipeline.games.rr2 import fingerprint
from pipeline.tlc import ne_container, progress

GAME_ID = "rr2"
TITLE = "Reader Rabbit 2"
WAVE_TYPE_ID = 144
WAVE_TYPE_NAME = "SND"


class UnknownResourceTypeError(ValueError):
    pass


def locate(retail_path):
    return fingerprint.locate(retail_path)


def container_name(file_name):
    return os.path.splitext(file_name)[0].upper()


def is_wave(blob):
    return len(blob) >= 12 and blob[:4] == b"RIFF" and blob[8:12] == b"WAVE"


def named_types(parsed, file_name):
    types = {type_name: dict(entries) for type_name, entries in parsed["types"].items()}
    for type_id, entries in sorted(parsed["unnamed"].items()):
        if type_id != WAVE_TYPE_ID:
            raise UnknownResourceTypeError(f"{file_name}: unnamed resource type {type_id}")
        for resource_id, blob in sorted(entries.items()):
            if not is_wave(blob):
                raise UnknownResourceTypeError(f"{file_name}: type {type_id} id {resource_id} is not a RIFF WAVE")
            target = types.setdefault(WAVE_TYPE_NAME, {})
            if resource_id in target:
                raise UnknownResourceTypeError(f"{file_name}: {WAVE_TYPE_NAME} id {resource_id} already present")
            target[resource_id] = blob
    return types


def load(retail_path):
    source = fingerprint.open_source(retail_path)
    file_bytes = fingerprint.read_required(source)
    containers = {}
    resources = {}
    total = len(fingerprint.CONTAINER_FILES)
    for index, file_name in enumerate(fingerprint.CONTAINER_FILES, start=1):
        progress.report("containers", index, total)
        parsed = ne_container.parse(file_bytes[file_name], file_name)
        types = named_types(parsed, file_name)
        name = container_name(file_name)
        containers[name] = {
            "file": file_name,
            "types": {type_name: len(entries) for type_name, entries in sorted(types.items())},
        }
        for type_name, entries in types.items():
            for resource_id, blob in entries.items():
                resources.setdefault(type_name, {})[f"{name}:{resource_id}"] = blob
    return {
        "source": source,
        "file_bytes": file_bytes,
        "containers": containers,
        "resources": resources,
    }
