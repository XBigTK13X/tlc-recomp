import concurrent.futures
import os
import tempfile

from pipeline.games.rrf import table_readers
from pipeline.tlc import movie, progress

WORKER_LIMIT = 8


def entry_name(key):
    return f"{key}.ogv"


def transcode_one(smacker_bytes, work_directory, stem):
    header = movie.parse_header(smacker_bytes)
    source_path = os.path.join(work_directory, stem + ".smk")
    output_path = os.path.join(work_directory, stem + ".ogv")
    with open(source_path, "wb") as file_handle:
        file_handle.write(smacker_bytes)
    movie.transcode(source_path, output_path, header)
    with open(output_path, "rb") as file_handle:
        return file_handle.read(), header


def transcode_all(movie_files, work_directory):
    results = {}
    workers = min(WORKER_LIMIT, os.cpu_count() or 1)
    with tempfile.TemporaryDirectory(dir=work_directory) as scratch:
        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as executor:
            pending = {}
            for file_name, smacker_bytes in movie_files.items():
                key = table_readers.movie_file_key(file_name)
                pending[executor.submit(transcode_one, smacker_bytes, scratch, key.replace("/", "_"))] = key
            for index, future in enumerate(concurrent.futures.as_completed(pending), start=1):
                progress.report("transcode movies", index, len(pending))
                results[pending[future]] = future.result()
    return dict(sorted(results.items()))


def write(writer, transcoded):
    headers = {}
    for key, (ogg_bytes, header) in transcoded.items():
        writer.add_bytes(entry_name(key), ogg_bytes, compress=False)
        headers[key] = {name: header[name] for name in ("width", "height", "frames", "duration")}
    return headers
