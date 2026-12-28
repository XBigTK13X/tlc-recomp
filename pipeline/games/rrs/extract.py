import os
import sys

from pipeline.games.rrs import catalog, data_tables, fingerprint, pack_entries, resources as resource_types
from pipeline.games.rrs.research.retail_layout import CURSOR_NORMAL
from pipeline.games.rrs.resources import UnknownResourceTypeError
from pipeline.tlc import movie, ne_container, pack_writer, progress, vorbis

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


def parse_all(loaded, type_name, label):
    entries = loaded["resources"][type_name]
    parser = resource_types.reader(type_name)
    keys = pack_entries.sorted_keys(entries)
    parsed = {}
    for index, key in enumerate(keys, start=1):
        progress.report(label, index, len(keys))
        parsed[key] = parser(entries[key])
    return parsed


def build(loaded):
    executable = loaded["file_bytes"][fingerprint.EXECUTABLE]
    return {
        "palettes": pack_entries.screen_palettes(parse_all(loaded, "RRGB", "palettes")),
        "sequences": parse_all(loaded, "ASEQ", "sequences"),
        "compositions": parse_all(loaded, "COMB", "compositions"),
        "sounds": parse_all(loaded, "WAVE", "sounds"),
        "lips": parse_all(loaded, "LIPS", "lips"),
        "fonts": parse_all(loaded, "NFNT", "fonts"),
        "texts": parse_all(loaded, "TEXT", "texts"),
        "cursor": resource_types.read_cursors(executable)[CURSOR_NORMAL],
        "tables": data_tables.extract(executable, loaded),
    }


def transcode_movies(loaded, work_directory):
    movies = {}
    stems = sorted(loaded["movies"])
    for index, stem in enumerate(stems, start=1):
        progress.report("movies", index, len(stems))
        smacker_bytes = loaded["movies"][stem]
        header = movie.parse_header(smacker_bytes)
        source_path = os.path.join(work_directory, f"rrs_{stem}.smk")
        output_path = os.path.join(work_directory, f"rrs_{stem}.ogv")
        try:
            with open(source_path, "wb") as file_handle:
                file_handle.write(smacker_bytes)
            movie.transcode(source_path, output_path, header)
            with open(output_path, "rb") as file_handle:
                movies[stem] = {"bytes": file_handle.read(), "header": header}
        finally:
            for path in (source_path, output_path):
                if os.path.exists(path):
                    os.remove(path)
    return movies


def manifest(loaded, built):
    header_fields = ("width", "height", "frames", "duration")
    return {
        "format_version": pack_writer.FORMAT_VERSION,
        "sound_encoding": vorbis.describe(pack_entries.SOUND_QUALITY),
        "game_id": GAME_ID,
        "title": TITLE,
        "retail_version_text": "",
        "retail_hashes": fingerprint.hash_files(loaded["file_bytes"]),
        "counts": pack_entries.counts(built),
        "containers": loaded["containers"],
        "movies": {
            stem: {field: entry["header"][field] for field in header_fields} for stem, entry in built["movies"].items()
        },
    }


def write_pack(pack_path, loaded, built):
    writer = pack_writer.PackWriter(pack_path)
    pack_entries.write_resources(writer, loaded, built)
    writer.add_json("manifest.json", manifest(loaded, built), compress=False)
    writer.close()
    return pack_entries.counts(built)


def extract(retail_path, pack_path, catalog_dir):
    movie.require_tools()
    loaded = load(retail_path)
    built = build(loaded)
    pack_directory = os.path.dirname(os.path.abspath(pack_path))
    os.makedirs(pack_directory, exist_ok=True)
    built["movies"] = transcode_movies(loaded, pack_directory)
    counts = write_pack(pack_path, loaded, built)
    if catalog_dir is not None:
        catalog.write(catalog_dir, built)
    print(f"wrote {pack_path}: {counts}")
    return counts


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrs.extract <retail_path> <pack_path> <catalog_dir>", file=sys.stderr)
        return 2
    retail_path, pack_path, catalog_dir = arguments
    try:
        extract(retail_path, pack_path, catalog_dir)
    except movie.MovieError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
