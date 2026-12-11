import os

from pipeline.games.rr3 import fingerprint
from pipeline.tlc import ne_container, progress

GAME_ID = "rr3"
TITLE = "Reader Rabbit 3"


class UnknownResourceTypeError(ValueError):
    pass


def locate(retail_path):
    return fingerprint.locate(retail_path)


def container_name(file_name):
    return os.path.splitext(file_name)[0].upper()


def named_types(parsed, file_name):
    if parsed["unnamed"]:
        type_ids = ", ".join(str(type_id) for type_id in sorted(parsed["unnamed"]))
        raise UnknownResourceTypeError(f"{file_name}: unnamed resource type {type_ids}")
    return {type_name: dict(entries) for type_name, entries in parsed["types"].items()}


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
    music = {file_name: file_bytes[file_name] for file_name in fingerprint.MUSIC_FILES}
    return {
        "source": source,
        "file_bytes": file_bytes,
        "containers": containers,
        "resources": resources,
        "music": music,
    }
