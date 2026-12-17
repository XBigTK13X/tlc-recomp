import os

from pipeline.games.rrk import fingerprint, libraries
from pipeline.tlc import progress

GAME_ID = "rrk"
TITLE = "Reader Rabbit's Kindergarten"


def locate(retail_path):
    return fingerprint.locate(retail_path)


def library_name(file_name):
    return os.path.splitext(file_name)[0]


def load(retail_path):
    source = fingerprint.open_source(retail_path)
    file_bytes = fingerprint.read_required(source)
    parsed_libraries = {}
    resources = {kind: {} for kind in libraries.KIND_STORAGES}
    total = len(fingerprint.LIBRARY_FILES)
    for index, file_name in enumerate(fingerprint.LIBRARY_FILES, start=1):
        progress.report("libraries", index, total)
        name = library_name(file_name)
        path = fingerprint.relative_path(file_name)
        parsed = libraries.parse(file_bytes[path], name)
        parsed["file"] = path
        parsed_libraries[name] = parsed
        for (kind, resource_id), entry in parsed["resources"].items():
            resources[kind][f"{name}:{resource_id}"] = entry["payload"]
    return {"source": source, "file_bytes": file_bytes, "libraries": parsed_libraries, "resources": resources}
