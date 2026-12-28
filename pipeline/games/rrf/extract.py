import os
import sys

from pipeline.games.rrf import catalog, cursors, data_tables, df_container, fingerprint, movies, pack_entries, resources, unused_resources
from pipeline.tlc import movie, pack_writer, progress, vorbis

GAME_ID = "rrf"
TITLE = "Reader Rabbit's 1st Grade"


def locate(retail_path):
    return fingerprint.locate(retail_path)


def load(retail_path):
    source = fingerprint.open_source(retail_path)
    file_bytes = {name: source.read(name) for name in (fingerprint.EXECUTABLE, fingerprint.SETTINGS_FILE)}
    entries = {}
    total = len(fingerprint.CONTAINER_FILES)
    for index, file_name in enumerate(fingerprint.CONTAINER_FILES, start=1):
        progress.report("containers", index, total)
        name = df_container.container_name(file_name)
        entries[name] = df_container.parse(source.read(file_name), name)
    containers = {
        name: {resource_id: entry["payload"] for resource_id, entry in parsed.items()} for name, parsed in entries.items()
    }
    movies = {}
    total = len(fingerprint.MOVIE_FILES)
    for index, file_name in enumerate(fingerprint.MOVIE_FILES, start=1):
        progress.report("movies", index, total)
        movies[file_name] = source.read(file_name)
    return {"source": source, "file_bytes": file_bytes, "entries": entries, "containers": containers, "movies": movies}


def build(loaded):
    found = resources.collect(loaded)
    executable = loaded["file_bytes"][fingerprint.EXECUTABLE]
    built = pack_entries.decode(found)
    built["cursors"] = cursors.decode_all(executable)
    built["tables"] = data_tables.extract(executable, found)
    return built


def write_pack(pack_path, loaded, built, transcoded):
    writer = pack_writer.PackWriter(pack_path)
    counts = pack_entries.write(writer, built, built["tables"])
    headers = movies.write(writer, transcoded)
    counts["movies"] = len(headers)
    writer.add_json(
        "manifest.json",
        {
            "format_version": pack_writer.FORMAT_VERSION,
            "sound_encoding": vorbis.describe(pack_entries.SOUND_QUALITY),
            "game_id": GAME_ID,
            "title": TITLE,
            "retail_version_text": "",
            "retail_hashes": fingerprint.hash_files(fingerprint.read_required(loaded["source"])),
            "counts": counts,
            "movies": headers,
        },
        compress=False,
    )
    writer.close()
    return counts


def extract(retail_path, pack_path, catalog_dir):
    movie.require_tools()
    loaded = load(retail_path)
    built = build(loaded)
    pack_directory = os.path.dirname(os.path.abspath(pack_path))
    os.makedirs(pack_directory, exist_ok=True)
    transcoded = movies.transcode_all(unused_resources.packed_movies(loaded["movies"]), pack_directory)
    counts = write_pack(pack_path, loaded, unused_resources.packed(built), transcoded)
    if catalog_dir is not None:
        catalog.write(catalog_dir, built)
    print(f"wrote {pack_path}: {counts}")
    return counts


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrf.extract <retail_path> <pack_path> <catalog_dir>", file=sys.stderr)
        return 2
    try:
        extract(*arguments)
    except (movie.MovieError, fingerprint.RetailNotFoundError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
