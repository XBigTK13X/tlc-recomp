import datetime
import importlib
import json
import os
import sys
import traceback
import zipfile

from pipeline import build_config, launcher_covers, pack_cache
from pipeline.tlc import vorbis

REGISTRY_FILE_NAME = "registry.json"
REGISTRY_FORMAT_VERSION = 1
PACK_EXTENSION = ".tlczip"
PARTIAL_SUFFIX = ".partial"
REBUILD_FLAG = "--rebuild"


def load_pipeline_module(game_id):
    module_name = f"pipeline.games.{game_id}.extract"
    try:
        return importlib.import_module(module_name)
    except ModuleNotFoundError as error:
        if error.name is not None and module_name.startswith(error.name):
            return None
        raise


def portal_module_directory(portal_directory, game_id):
    return os.path.join(portal_directory, "game", game_id)


def skip_reason(entry, pipeline_module, portal_directory):
    if not entry.enabled:
        return "disabled in build.json"
    if entry.retail_path == "":
        return "no retail_path"
    if pipeline_module is None:
        return f"no pipeline module pipeline.games.{entry.game_id}"
    if getattr(pipeline_module, "GAME_ID", None) != entry.game_id:
        return f"pipeline module reports GAME_ID {getattr(pipeline_module, 'GAME_ID', None)}"
    if not callable(getattr(pipeline_module, "extract", None)):
        return f"pipeline module pipeline.games.{entry.game_id} has no extract"
    if not os.path.isdir(portal_module_directory(portal_directory, entry.game_id)):
        return f"no portal module folder game/{entry.game_id}"
    return ""


def read_manifest(pack_path):
    with zipfile.ZipFile(pack_path) as archive:
        return json.loads(archive.read("manifest.json").decode("utf-8"))


def registry_entry(entry, manifest):
    return {
        "game_id": entry.game_id,
        "title": entry.title,
        "pack": f"res://retail/{entry.game_id}{PACK_EXTENSION}",
        "module": f"res://game/{entry.game_id}/{entry.game_id}_module.gd",
        "retail_version_text": str(manifest.get("retail_version_text", "")),
    }


def remove_if_present(path):
    if os.path.exists(path):
        os.remove(path)


def build_one(entry, pipeline_module, output_directory):
    pack_path = os.path.join(output_directory, entry.game_id + PACK_EXTENSION)
    partial_path = pack_path + PARTIAL_SUFFIX
    remove_if_present(partial_path)
    try:
        options = {}
        if entry.soundfont_path:
            options["soundfont_path"] = entry.soundfont_path
        if entry.font_path:
            options["font_path"] = entry.font_path
        pipeline_module.extract(entry.retail_path, partial_path, None, **options)
        manifest = read_manifest(partial_path)
        if manifest.get("game_id") != entry.game_id:
            raise ValueError(f"pack manifest reports game_id {manifest.get('game_id')}")
        os.replace(partial_path, pack_path)
        return manifest
    finally:
        remove_if_present(partial_path)


def delete_stale_packs(output_directory, kept_game_ids):
    deleted = []
    for file_name in sorted(os.listdir(output_directory)):
        if file_name.endswith(PARTIAL_SUFFIX):
            os.remove(os.path.join(output_directory, file_name))
            continue
        game_id, extension = os.path.splitext(file_name)
        if extension not in (PACK_EXTENSION, pack_cache.STAMP_EXTENSION) or game_id in kept_game_ids:
            continue
        os.remove(os.path.join(output_directory, file_name))
        deleted.append(file_name)
    return deleted


def write_registry(output_directory, games):
    registry = {
        "format_version": REGISTRY_FORMAT_VERSION,
        "built_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "games": games,
    }
    registry_path = os.path.join(output_directory, REGISTRY_FILE_NAME)
    with open(registry_path, "w", encoding="utf-8") as handle:
        json.dump(registry, handle, indent=2)
        handle.write("\n")
    return registry_path


def current_manifest(entry, pack_path, inputs, rebuild):
    reasons = ["rebuild requested"] if rebuild else pack_cache.rebuild_reasons(pack_path, inputs)
    if not reasons:
        try:
            return read_manifest(pack_path)
        except (OSError, KeyError, ValueError, zipfile.BadZipFile):
            reasons = ["pack is unreadable"]
    print(f"extracting {entry.game_id}: {', '.join(reasons)}", flush=True)
    return None


def build_or_reuse(entry, pipeline_module, output_directory, rebuild):
    pack_path = os.path.join(output_directory, entry.game_id + PACK_EXTENSION)
    inputs = pack_cache.input_stamp(entry)
    manifest = current_manifest(entry, pack_path, inputs, rebuild)
    if manifest is not None:
        print(f"{entry.game_id} is unchanged, keeping its pack", flush=True)
        return manifest
    manifest = build_one(entry, pipeline_module, output_directory)
    pack_cache.write_stamp(pack_path, inputs)
    return manifest


def build(entries, output_directory, portal_directory, module_loader=load_pipeline_module, rebuild=False):
    os.makedirs(output_directory, exist_ok=True)
    planned = []
    for entry in entries:
        pipeline_module = module_loader(entry.game_id) if entry.enabled else None
        reason = skip_reason(entry, pipeline_module, portal_directory)
        if reason != "":
            print(f"skip {entry.game_id}: {reason}")
            continue
        planned.append((entry, pipeline_module))
    if planned:
        vorbis.require_encoder()
    games = []
    failures = []
    for index, (entry, pipeline_module) in enumerate(planned, start=1):
        print(f"[{index}/{len(planned)}] {entry.game_id} from {entry.retail_path}", flush=True)
        try:
            manifest = build_or_reuse(entry, pipeline_module, output_directory, rebuild)
        except Exception as error:
            traceback.print_exc()
            failures.append((entry.game_id, f"{type(error).__name__}: {error}"))
            continue
        games.append(registry_entry(entry, manifest))
    kept_game_ids = {game["game_id"] for game in games}
    for file_name in delete_stale_packs(output_directory, kept_game_ids):
        print(f"deleted stale pack {file_name}")
    launcher_covers.sync_covers(launcher_covers.default_cover_directory(portal_directory), output_directory, kept_game_ids)
    registry_path = write_registry(output_directory, games)
    print(f"wrote {registry_path} with {len(games)} game(s): {', '.join(sorted(kept_game_ids))}")
    return games, failures


def read_registry_game_ids(output_directory):
    registry_path = os.path.join(output_directory, REGISTRY_FILE_NAME)
    if not os.path.isfile(registry_path):
        return None
    with open(registry_path, encoding="utf-8") as handle:
        registry = json.load(handle)
    return {game["game_id"] for game in registry.get("games", [])}


def extraction_reasons(entries, output_directory, portal_directory, module_loader=load_pipeline_module):
    registered = read_registry_game_ids(output_directory)
    if registered is None:
        return [f"no {REGISTRY_FILE_NAME}"]
    reasons = []
    for entry in entries:
        pipeline_module = module_loader(entry.game_id) if entry.enabled else None
        if skip_reason(entry, pipeline_module, portal_directory) != "":
            continue
        if entry.game_id not in registered:
            reasons.append(f"{entry.game_id} is not in {REGISTRY_FILE_NAME}")
        elif not os.path.isfile(os.path.join(output_directory, f"{entry.game_id}{PACK_EXTENSION}")):
            reasons.append(f"{entry.game_id}{PACK_EXTENSION} is missing")
    return reasons


def check_main(arguments):
    if len(arguments) != 2:
        print("usage: python -m pipeline.build_portal --check <build_json_path> <retail_output_directory>", file=sys.stderr)
        return 2
    build_json_path, output_directory = arguments
    output_directory = os.path.abspath(output_directory)
    try:
        entries = build_config.parse(build_json_path)
    except build_config.BuildConfigError as error:
        print(error, file=sys.stderr)
        return 1
    reasons = extraction_reasons(entries, output_directory, os.path.dirname(output_directory))
    for reason in reasons:
        print(f"extraction needed: {reason}")
    return 1 if reasons else 0


def main(arguments):
    if arguments and arguments[0] == "--check":
        return check_main(arguments[1:])
    rebuild = REBUILD_FLAG in arguments
    arguments = [argument for argument in arguments if argument != REBUILD_FLAG]
    if len(arguments) != 2:
        print("usage: python -m pipeline.build_portal [--rebuild] <build_json_path> <retail_output_directory>", file=sys.stderr)
        return 2
    build_json_path, output_directory = arguments
    output_directory = os.path.abspath(output_directory)
    try:
        entries = build_config.parse(build_json_path)
    except build_config.BuildConfigError as error:
        print(error, file=sys.stderr)
        return 1
    try:
        games, failures = build(entries, output_directory, os.path.dirname(output_directory), rebuild=rebuild)
    except vorbis.VorbisError as error:
        print(error, file=sys.stderr)
        return 1
    if failures:
        for game_id, message in failures:
            print(f"FAILED {game_id}: {message}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
