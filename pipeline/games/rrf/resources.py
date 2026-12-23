from pipeline.games.rrf import entries, table_readers

MOVIE = "movie"
CONTAINER_ORDER = ("HD", "CD")


def collect(loaded):
    chosen = {}
    for container_name in reversed(CONTAINER_ORDER):
        for resource_id, entry in loaded["entries"][container_name].items():
            chosen[resource_id] = (container_name, entry)
    resources = {MOVIE: {table_readers.movie_file_key(name): data for name, data in loaded["movies"].items()}}
    for resource_id, (container_name, entry) in sorted(chosen.items()):
        decoded = entries.decode(entry, f"{container_name}:{resource_id}")
        resources.setdefault(decoded["kind"], {})[str(resource_id)] = decoded["payload"]
    return resources
