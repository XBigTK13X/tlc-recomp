import os
import sys

from pipeline import build_config
from pipeline.games.rrk import animations, catalog, data_tables, fingerprint, fonts, graphics, libraries, pack_entries, sounds, texts
from pipeline.tlc import movie, pack_writer, progress, vorbis

GAME_ID = "rrk"
TITLE = "Reader Rabbit's Kindergarten"
SOUND_QUALITY = 3
MOVIE_SOURCE = "TYPHOON/surf.smk"
MOVIE_ENTRY = "movies/surf.ogv"
MOVIE_WORK_NAME = "rrk_surf.ogv"
REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
KIND_FOLDERS = {"ANI": "sheets", "CUR": "cursors"}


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


def sorted_keys(entries):
    return sorted(entries, key=lambda key: (key.split(":")[-2], int(key.split(":")[-1]), key))


def entry_path(folder, key, extension):
    parts = key.split(":")
    return f"{folder}/{parts[-2]}/{parts[-1]}.{extension}"


def build(loaded):
    built = {
        "backdrops": graphics.decode_all(loaded),
        "animations": animations.decode_all(loaded),
        "clips": sounds.decode_all(loaded),
        "texts": texts.decode_all(loaded),
    }
    built["tables"] = data_tables.extract(loaded["file_bytes"][fingerprint.relative_path(fingerprint.EXECUTABLE)], loaded)
    return built


def transcode_movie(loaded, work_directory):
    smacker_bytes = loaded["file_bytes"][MOVIE_SOURCE]
    header = movie.parse_header(smacker_bytes)
    source_path = os.path.join(work_directory, "rrk_surf.smk")
    output_path = os.path.join(work_directory, MOVIE_WORK_NAME)
    with open(source_path, "wb") as file_handle:
        file_handle.write(smacker_bytes)
    try:
        movie.transcode(source_path, output_path, header)
        with open(output_path, "rb") as file_handle:
            return file_handle.read(), header
    finally:
        for path in (source_path, output_path):
            if os.path.exists(path):
                os.remove(path)


def write_backdrops(writer, built):
    keys = sorted_keys(built["backdrops"])
    for index, key in enumerate(keys, start=1):
        progress.report("pack backgrounds", index, len(keys))
        backdrop = built["backdrops"][key]
        writer.add_bytes(entry_path("palettes", key, "pal"), pack_entries.display_palette(backdrop.palette), compress=False)
        writer.add_png(entry_path("backgrounds", key, "png"), pack_entries.background_png(backdrop))


def write_animations(writer, built, loaded):
    keys = sorted_keys(built["animations"])
    built["cels"] = {}
    for index, key in enumerate(keys, start=1):
        progress.report("pack sheets", index, len(keys))
        folder = KIND_FOLDERS[key.split(":")[0]]
        document, png_bytes, cels = pack_entries.animation_entries(built["animations"][key], loaded, key.split(":")[-2])
        built["cels"][key] = cels
        writer.add_json(entry_path(folder, key, "json"), document, compress=False)
        writer.add_png(entry_path(folder, key, "png"), png_bytes)


def write_sounds(writer, built):
    keys = sorted_keys(built["clips"])
    sound_formats = {}
    sound_data = {}
    clips = [built["clips"][key] for key in keys]
    jobs = [({"channels": clip.channels, "bits": clip.bits, "pcm": clip.pcm}, clip.playback_rate) for clip in clips]
    encoded = vorbis.encode_all(jobs, SOUND_QUALITY)
    for index, (key, clip, payload) in enumerate(zip(keys, clips, encoded), start=1):
        progress.report("pack sounds", index, len(keys))
        writer.add_bytes(entry_path("sounds", key, "ogg"), payload, compress=False)
        format_key = f"{clip.playback_rate}Hz_{clip.bits}bit_{clip.channels}ch"
        sound_formats[format_key] = sound_formats.get(format_key, 0) + 1
        sound_data[key] = {
            "pan": clip.pan,
            "volume": clip.volume,
            "playback_rate": clip.playback_rate,
            "wav_rate": clip.wav_rate,
            "duration_ms": clip.duration_ms,
        }
    writer.add_json("data/sounds.json", sound_data, compress=False)
    return dict(sorted(sound_formats.items()))


def write_pack(pack_path, loaded, built, font_bytes, movie_bytes, movie_header):
    writer = pack_writer.PackWriter(pack_path)
    write_backdrops(writer, built)
    write_animations(writer, built, loaded)
    sound_formats = write_sounds(writer, built)
    writer.add_json("data/texts.json", built["texts"], compress=False)
    writer.add_json("data/tables.json", built["tables"], compress=False)
    writer.add_bytes(fonts.PACK_ENTRY, font_bytes, compress=False)
    writer.add_bytes(MOVIE_ENTRY, movie_bytes, compress=False)
    counts = {
        "backgrounds": len(built["backdrops"]),
        "palettes": len(built["backdrops"]),
        "sheets": sum(1 for key in built["animations"] if key.startswith("ANI:")),
        "cursors": sum(1 for key in built["animations"] if key.startswith("CUR:")),
        "sounds": len(built["clips"]),
        "texts": len(built["texts"]),
        "fonts": 1,
        "movies": 1,
        "sound_formats": sound_formats,
    }
    writer.add_json(
        "manifest.json",
        {
            "format_version": pack_writer.FORMAT_VERSION,
            "sound_encoding": vorbis.describe(SOUND_QUALITY),
            "game_id": GAME_ID,
            "title": TITLE,
            "retail_version_text": "",
            "retail_hashes": fingerprint.hash_files(loaded["file_bytes"]),
            "counts": counts,
            "movie": {"width": movie_header["width"], "height": movie_header["height"], "frames": movie_header["frames"], "duration": movie_header["duration"]},
            "libraries": sorted(loaded["libraries"]),
        },
        compress=False,
    )
    writer.close()
    return counts


def extract(retail_path, pack_path, catalog_dir, font_path=""):
    font_bytes = fonts.read(font_path)
    movie.require_tools()
    loaded = load(retail_path)
    built = build(loaded)
    pack_directory = os.path.dirname(os.path.abspath(pack_path))
    os.makedirs(pack_directory, exist_ok=True)
    movie_bytes, movie_header = transcode_movie(loaded, pack_directory)
    counts = write_pack(pack_path, loaded, built, font_bytes, movie_bytes, movie_header)
    if catalog_dir is not None:
        catalog.write(catalog_dir, built)
    print(f"wrote {pack_path}: {counts}")
    return counts


def configured_font(build_json_path):
    for entry in build_config.parse(build_json_path):
        if entry.game_id == GAME_ID:
            return entry.font_path
    return ""


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrk.extract <retail_path> <pack_path> <catalog_dir>", file=sys.stderr)
        return 2
    retail_path, pack_path, catalog_dir = arguments
    try:
        font_path = configured_font(os.path.join(REPOSITORY_ROOT, build_config.BUILD_CONFIG_NAME))
        extract(retail_path, pack_path, catalog_dir, font_path)
    except (build_config.BuildConfigError, fonts.FontError, movie.MovieError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
