import re

from pipeline.tlc.compound_file import CompoundFile

HEADER_STREAM = "ResourceNames.H"
DESCRIPTOR_STREAM = "Resource.trd"
KIND_STORAGES = {"ANI": "Animation", "BCK": "BackDrop", "SND": "Sound", "STR": "String", "CUR": "Cursor"}
STREAM_KINDS = ("STR",)
DEFINE_PATTERN = re.compile(r"^#define\s+([A-Z]+)_(\w+)\s+(\d+)\s*//\s*(\S.*?)\s*$")

IGNORED_STREAMS = {
    ("Path3A", "Sound/Mus3a01/Mus3a0000.wav"): "byte-identical copy of the named stream",
    ("Path4D", "Sound/Bybcl013/TESTDIR.TMP"): "empty authoring leftover",
    ("Path5B", "Sound/sfx5B04/sfx5B04old.wav"): "superseded take kept beside the named stream",
}
MISSING_DESCRIPTORS = {
    ("Intro", "Sound/SPKOP05"): "shipped without a descriptor",
}


class LibraryError(ValueError):
    pass


def parse_header(text, label):
    rows = []
    seen_ids = set()
    seen_names = set()
    seen_storages = set()
    for line_number, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith("//"):
            continue
        match = DEFINE_PATTERN.match(stripped)
        if match is None:
            raise LibraryError(f"{label}: line {line_number} is not a resource define")
        prefix, name, number, comment = match.groups()
        if prefix not in KIND_STORAGES:
            raise LibraryError(f"{label}: line {line_number} has unknown kind {prefix}")
        resource_id = int(number)
        storage = f"{KIND_STORAGES[prefix]}/{comment.replace(chr(92), '/')}"
        if (prefix, resource_id) in seen_ids:
            raise LibraryError(f"{label}: {prefix} id {resource_id} is defined twice")
        if (prefix, name) in seen_names:
            raise LibraryError(f"{label}: {prefix}_{name} is defined twice")
        if storage in seen_storages:
            raise LibraryError(f"{label}: storage {storage} is named twice")
        seen_ids.add((prefix, resource_id))
        seen_names.add((prefix, name))
        seen_storages.add(storage)
        rows.append((prefix, name, resource_id, storage))
    return rows


def parse(data, library_name):
    compound = CompoundFile(data, library_name)
    rows = parse_header(compound.read(HEADER_STREAM).decode("latin-1"), library_name)
    unclaimed = set(compound.streams()) - {HEADER_STREAM}
    children = {}
    for path in unclaimed:
        children.setdefault(path.rpartition("/")[0], []).append(path)
    resources = {}
    for prefix, name, resource_id, storage in rows:
        if prefix in STREAM_KINDS:
            payload_stream, descriptor = storage, None
        else:
            payload_stream, descriptor = _storage_streams(compound, library_name, storage, children.get(storage, []))
        payload = compound.read(payload_stream)
        claimed = {payload_stream} if prefix in STREAM_KINDS else set(children[storage])
        unclaimed -= claimed
        resources[(prefix, resource_id)] = {
            "name": name,
            "storage": storage,
            "payload_stream": payload_stream,
            "payload": payload,
            "descriptor": descriptor,
        }
    if unclaimed:
        raise LibraryError(f"{library_name}: no define names {', '.join(sorted(unclaimed))}")
    return {"names": rows, "resources": resources}


def _storage_streams(compound, library_name, storage, streams):
    if not streams:
        raise LibraryError(f"{library_name}: missing storage {storage}")
    descriptor_stream = f"{storage}/{DESCRIPTOR_STREAM}"
    payload_streams = sorted(
        path for path in streams if path != descriptor_stream and (library_name, path) not in IGNORED_STREAMS
    )
    if len(payload_streams) != 1:
        raise LibraryError(f"{library_name}: {storage} holds {len(payload_streams)} payload streams")
    if descriptor_stream in streams:
        return payload_streams[0], compound.read(descriptor_stream)
    if (library_name, storage) not in MISSING_DESCRIPTORS:
        raise LibraryError(f"{library_name}: {storage} has no {DESCRIPTOR_STREAM}")
    return payload_streams[0], None
