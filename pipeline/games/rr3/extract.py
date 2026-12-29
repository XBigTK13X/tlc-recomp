import os
import re
import sys

from pipeline import build_config
from pipeline.games.rr3 import catalog, data_tables, fingerprint, fonts, graphics, music, sheets, sounds, texts
from pipeline.tlc import ne_container, pack_writer, palette, progress, resource_export, sound, vorbis
from pipeline.tlc.pe_image import PeImage

GAME_ID = "rr3"
TITLE = "Reader Rabbit 3"
RESOURCE_TYPES = ("FFFF", "FNT_", "GGGG", "RRGB", "SNDB", "TTTT", "WAVX")
MUSIC_CONTAINER = "MUSIC"
SOUND_QUALITY = 3
VERSION_PATTERN = re.compile(rb"(v\d+(?:\.\d+)*)Copyright \x00([^\x00]+)\x00")
REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


class UnknownResourceTypeError(ValueError):
    pass


class PaletteIdCollisionError(ValueError):
    pass


class VersionTextError(ValueError):
    pass


def locate(retail_path):
    return fingerprint.locate(retail_path)


def container_name(file_name):
    return os.path.splitext(file_name)[0].upper()


def named_types(parsed, file_name):
    if parsed["unnamed"]:
        type_ids = ", ".join(str(type_id) for type_id in sorted(parsed["unnamed"]))
        raise UnknownResourceTypeError(f"{file_name}: unnamed resource type {type_ids}")
    return {type_name: dict(entries) for type_name, entries in parsed["types"].items()}


def load(retail_path):
    source = fingerprint.open_source(retail_path)
    file_bytes = fingerprint.read_required(source)
    containers = {}
    resources = {}
    total = len(fingerprint.CONTAINER_FILES)
    for index, file_name in enumerate(fingerprint.CONTAINER_FILES, start=1):
        progress.report("containers", index, total)
        parsed = ne_container.parse(file_bytes[file_name], file_name)
        types = named_types(parsed, file_name)
        name = container_name(file_name)
        containers[name] = {
            "file": file_name,
            "types": {type_name: len(entries) for type_name, entries in sorted(types.items())},
        }
        for type_name, entries in types.items():
            for resource_id, blob in entries.items():
                resources.setdefault(type_name, {})[f"{name}:{resource_id}"] = blob
    music = {file_name: file_bytes[file_name] for file_name in fingerprint.MUSIC_FILES}
    return {
        "source": source,
        "file_bytes": file_bytes,
        "containers": containers,
        "resources": resources,
        "music": music,
    }


def sorted_keys(entries):
    return sorted(entries, key=lambda key: (key.split(":")[0], int(key.split(":")[1])))


def entry_path(folder, key, extension):
    container, resource_id = key.split(":")
    return f"{folder}/{container}/{resource_id}.{extension}"


def parse_all(label, entries, parser):
    keys = sorted_keys(entries)
    parsed = {}
    for index, key in enumerate(keys, start=1):
        progress.report(label, index, len(keys))
        parsed[key] = parser(entries[key])
    return parsed


def require_unique_palette_ids(palette_keys):
    owners = {}
    for key in sorted_keys(palette_keys):
        container, resource_id = key.split(":")
        if resource_id in owners:
            raise PaletteIdCollisionError(f"palette id {resource_id} is in {owners[resource_id]} and {container}")
        owners[resource_id] = container


def retail_version_text(executable_bytes):
    found = set(VERSION_PATTERN.findall(executable_bytes))
    if len(found) != 1:
        raise VersionTextError(f"{fingerprint.EXECUTABLE} has {len(found)} version and copyright strings")
    version, owner = found.pop()
    return f"Copyright \u00a9 {owner.decode('latin-1').strip()} {version.decode('ascii')}"


def render_music(music_files, soundfont_path, work_directory):
    rendered = {}
    names = sorted(music_files)
    for index, file_name in enumerate(names, start=1):
        progress.report("music", index, len(names))
        key = f"{MUSIC_CONTAINER}:{container_name(file_name)}"
        rendered[key] = music.render(music_files[file_name], soundfont_path, work_directory)
    return rendered


def build(loaded):
    resources = loaded["resources"]
    if sorted(resources) != sorted(RESOURCE_TYPES):
        raise UnknownResourceTypeError(f"resource types {sorted(resources)} differ from {sorted(RESOURCE_TYPES)}")
    require_unique_palette_ids(resources["RRGB"])
    executable_bytes = loaded["file_bytes"][fingerprint.EXECUTABLE]
    graphic_entries = parse_all("graphics", resources["GGGG"], sheets.parse_graphic)
    for key, donor in sheets.CEL_DONORS.items():
        graphic_entries[key] = ("sheet", sheets.from_sequence_blob(resources["GGGG"][key], resources["GGGG"][donor]))
    for key in sheets.DELTA_MOVIES:
        graphic_entries[key] = ("sheet", sheets.from_sequence_blob(resources["GGGG"][key], is_delta_movie=True))
    for key, (kind, parsed) in graphic_entries.items():
        if kind == "sheet":
            sheets.require_paired_cels(key, parsed)
    directory = {("WAVX", int(key.split(":")[1])) for key in resources["WAVX"]}
    tables = data_tables.build_tables(PeImage(executable_bytes), resources)
    data_tables.validate_against_resources(tables, resources)
    return {
        "version_text": retail_version_text(executable_bytes),
        "palettes": parse_all("palettes", resources["RRGB"], graphics.parse_palette),
        "backgrounds": {key: parsed for key, (kind, parsed) in graphic_entries.items() if kind == "background"},
        "sheets": {key: parsed for key, (kind, parsed) in graphic_entries.items() if kind == "sheet"},
        "sounds": parse_all("sounds", resources["WAVX"], sounds.parse_wavx),
        "fonts": fonts.parse_all(resources["FNT_"]),
        "texts": parse_all("texts", resources["TTTT"], texts.parse_text),
        "phrases": parse_all("phrases", resources["FFFF"], texts.parse_phrases),
        "sound_banks": parse_all("sound banks", resources["SNDB"], lambda blob: sounds.parse_bank(blob, directory)),
        "tables": tables,
    }


def write_pack(pack_path, loaded, built, rendered_music):
    writer = pack_writer.PackWriter(pack_path)
    for key in sorted_keys(built["palettes"]):
        writer.add_bytes(f"palettes/{key.split(':')[1]}.pal", palette.to_bytes(built["palettes"][key]))
    for key in sorted_keys(built["backgrounds"]):
        writer.add_png(entry_path("backgrounds", key, "png"), resource_export.background_png(built["backgrounds"][key]))
    sheet_keys = sorted_keys(built["sheets"])
    for index, key in enumerate(sheet_keys, start=1):
        progress.report("pack sheets", index, len(sheet_keys))
        document, png_bytes = sheets.entries(built["sheets"][key])
        writer.add_json(entry_path("sheets", key, "json"), document)
        writer.add_png(entry_path("sheets", key, "png"), png_bytes)
    sound_formats = {}
    sound_keys = sorted_keys(built["sounds"])
    for key in sound_keys:
        format_key = sound.format_key(built["sounds"][key])
        sound_formats[format_key] = sound_formats.get(format_key, 0) + 1
    clips = [(key, built["sounds"][key]) for key in sound_keys] + sorted(rendered_music.items())
    jobs = [(clip, clip["rate"]) for _, clip in clips]
    for index, ((key, _), encoded) in enumerate(zip(clips, vorbis.encode_all(jobs, SOUND_QUALITY)), start=1):
        progress.report("encode sounds", index, len(clips))
        writer.add_bytes(entry_path("sounds", key, "ogg"), encoded, compress=False)
    for key in sorted_keys(built["fonts"]):
        document, png_bytes = resource_export.font_entries(built["fonts"][key])
        writer.add_json(entry_path("fonts", key, "json"), document)
        writer.add_png(entry_path("fonts", key, "png"), png_bytes)
    writer.add_json("data/tables.json", built["tables"])
    writer.add_json("data/texts.json", built["texts"])
    writer.add_json("data/phrases.json", built["phrases"])
    writer.add_json("data/sound_banks.json", built["sound_banks"])
    counts = {
        "palettes": len(built["palettes"]),
        "backgrounds": len(built["backgrounds"]),
        "sheets": len(built["sheets"]),
        "sounds": len(built["sounds"]),
        "music": len(rendered_music),
        "fonts": len(built["fonts"]),
        "texts": len(built["texts"]),
        "phrases": len(built["phrases"]),
        "sound_banks": len(built["sound_banks"]),
        "tables": 1,
        "sound_formats": dict(sorted(sound_formats.items())),
    }
    writer.add_json(
        "manifest.json",
        {
            "format_version": pack_writer.FORMAT_VERSION,
            "sound_encoding": vorbis.describe(SOUND_QUALITY),
            "game_id": GAME_ID,
            "title": TITLE,
            "retail_version_text": built["version_text"],
            "retail_hashes": fingerprint.hash_files(loaded["file_bytes"]),
            "counts": counts,
            "containers": loaded["containers"],
        },
    )
    writer.close()
    return counts


def extract(retail_path, pack_path, catalog_dir, soundfont_path=""):
    music.require_synth(soundfont_path)
    loaded = load(retail_path)
    built = build(loaded)
    pack_directory = os.path.dirname(os.path.abspath(pack_path))
    os.makedirs(pack_directory, exist_ok=True)
    rendered_music = render_music(loaded["music"], soundfont_path, pack_directory)
    counts = write_pack(pack_path, loaded, built, rendered_music)
    if catalog_dir is not None:
        catalog.write(catalog_dir, built)
    print(f"wrote {pack_path}: {counts}")
    return counts


def configured_soundfont(build_json_path):
    for entry in build_config.parse(build_json_path):
        if entry.game_id == GAME_ID:
            return entry.soundfont_path
    return ""


def main(arguments):
    if len(arguments) != 3:
        print(
            "usage: python -m pipeline.games.rr3.extract <retail_path> <pack_path> <catalog_dir>",
            file=sys.stderr,
        )
        return 2
    retail_path, pack_path, catalog_dir = arguments
    try:
        soundfont_path = configured_soundfont(os.path.join(REPOSITORY_ROOT, build_config.BUILD_CONFIG_NAME))
        extract(retail_path, pack_path, catalog_dir, soundfont_path)
    except (build_config.BuildConfigError, music.MusicRenderError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
