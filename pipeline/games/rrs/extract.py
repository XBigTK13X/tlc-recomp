import os

from pipeline.games.rrs import fingerprint, resources as resource_types
from pipeline.games.rrs.resources import UnknownResourceTypeError
from pipeline.tlc import ne_container, progress

GAME_ID = "rrs"
TITLE = "Reader Rabbit's 2nd Grade"


class DuplicateResourceError(ValueError):
    pass


def locate(retail_path):
    return fingerprint.locate(retail_path)


def file_stem(file_name):
    return os.path.splitext(os.path.basename(file_name))[0]


def container_name(file_name):
    return file_stem(file_name).upper()


def named_types(parsed, file_name):
    if parsed["unnamed"]:
        type_ids = ", ".join(str(type_id) for type_id in sorted(parsed["unnamed"]))
        raise UnknownResourceTypeError(f"{file_name}: unnamed resource type {type_ids}")
    try:
        resource_types.require_known(parsed["types"])
    except UnknownResourceTypeError as error:
        raise UnknownResourceTypeError(f"{file_name}: {error}") from error
    return parsed["types"]


def collect_resources(container_bytes):
    containers = {}
    resources = {}
    total = len(container_bytes)
    for index, (file_name, data) in enumerate(container_bytes.items(), start=1):
        progress.report("containers", index, total)
        types = named_types(ne_container.parse(data, file_name), file_name)
        name = container_name(file_name)
        if name in containers:
            raise DuplicateResourceError(f"{file_name}: container {name} already loaded from {containers[name]['file']}")
        containers[name] = {
            "file": file_name,
            "types": {type_name: len(entries) for type_name, entries in sorted(types.items())},
        }
        for type_name, entries in types.items():
            for resource_id, blob in entries.items():
                resources.setdefault(type_name, {})[f"{name}:{resource_id}"] = blob
    return containers, resources


def load(retail_path):
    source = fingerprint.open_source(retail_path)
    file_bytes = fingerprint.read_required(source)
    containers, resources = collect_resources({name: file_bytes[name] for name in fingerprint.CONTAINER_FILES})
    return {
        "source": source,
        "file_bytes": file_bytes,
        "containers": containers,
        "resources": resources,
        "movies": {file_stem(name).lower(): file_bytes[name] for name in fingerprint.MOVIE_FILES},
    }
