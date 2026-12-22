from pipeline.games.rrf import df_container, fingerprint
from pipeline.tlc import progress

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
