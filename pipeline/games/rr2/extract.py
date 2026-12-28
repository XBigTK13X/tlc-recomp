import os
import re
import sys

from pipeline.games.rr2 import data_tables, fingerprint
from pipeline.tlc import (
    animation_sheet,
    background,
    bitmap_font,
    catalog,
    ne_container,
    pack_writer,
    palette,
    progress,
    resource_export,
    sound,
    vorbis,
)
from pipeline.tlc.pe_image import PeImage

GAME_ID = "rr2"
TITLE = "Reader Rabbit 2"
PLAYBACK_RATE = 22050
SOUND_QUALITY = 3
WAVE_TYPE_ID = 144
WAVE_TYPE_NAME = "SND"
VERSION_TEXT_KEY = "FONT:50"
COPYRIGHT_TEXT_KEY = "FONT:51"
VERSION_PATTERN = re.compile(r"\b[Vv] ?\d+(?:\.\d+)*\s*$")
CATALOG_PALETTE_HINTS = {
    "SIGNIN": ["RR2_256:800"],
    "RR2POP": ["MAINMENU:1000", "RR2_256:900"],
}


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


def is_wave(blob):
    return len(blob) >= 12 and blob[:4] == b"RIFF" and blob[8:12] == b"WAVE"


def named_types(parsed, file_name):
    types = {type_name: dict(entries) for type_name, entries in parsed["types"].items()}
    for type_id, entries in sorted(parsed["unnamed"].items()):
        if type_id != WAVE_TYPE_ID:
            raise UnknownResourceTypeError(f"{file_name}: unnamed resource type {type_id}")
        for resource_id, blob in sorted(entries.items()):
            if not is_wave(blob):
                raise UnknownResourceTypeError(f"{file_name}: type {type_id} id {resource_id} is not a RIFF WAVE")
            target = types.setdefault(WAVE_TYPE_NAME, {})
            if resource_id in target:
                raise UnknownResourceTypeError(f"{file_name}: {WAVE_TYPE_NAME} id {resource_id} already present")
            target[resource_id] = blob
    return types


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
    return {
        "source": source,
        "file_bytes": file_bytes,
        "containers": containers,
        "resources": resources,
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


def retail_version_text(texts):
    match = VERSION_PATTERN.search(texts[VERSION_TEXT_KEY])
    if match is None:
        raise VersionTextError(f"{VERSION_TEXT_KEY} has no version suffix")
    return f"{texts[COPYRIGHT_TEXT_KEY].strip()} {match.group(0).strip()}"


def build(loaded):
    resources = loaded["resources"]
    require_unique_palette_ids(resources["RRGB"])
    return {
        "palettes": parse_all("palettes", resources["RRGB"], palette.parse),
        "backgrounds": parse_all("backgrounds", resources["PMAP"], background.parse),
        "sheets": parse_all("sheets", resources["ASEQ"], animation_sheet.parse),
        "sounds": parse_all(
            "sounds",
            resources["SND"],
            lambda blob: (sound.parse(blob), sound.inspect(blob)),
        ),
        "fonts": parse_all("fonts", resources["NFNT"], bitmap_font.parse),
        "texts": {key: sound.decode_text(blob) for key, blob in resources["TEXT"].items()},
        "tables": data_tables.build_tables(PeImage(loaded["file_bytes"][fingerprint.EXECUTABLE]), resources),
    }


def write_pack(pack_path, loaded, built):
    data_tables.validate_against_resources(built["tables"], set(built["sounds"]))
    writer = pack_writer.PackWriter(pack_path)
    for key in sorted_keys(built["palettes"]):
        writer.add_bytes(f"palettes/{key.split(':')[1]}.pal", palette.to_bytes(built["palettes"][key]))
    for key in sorted_keys(built["backgrounds"]):
        writer.add_png(entry_path("backgrounds", key, "png"), resource_export.background_png(built["backgrounds"][key]))
    sheet_keys = sorted_keys(built["sheets"])
    for index, key in enumerate(sheet_keys, start=1):
        progress.report("pack sheets", index, len(sheet_keys))
        document, png_bytes = resource_export.sheet_entries(built["sheets"][key])
        writer.add_json(entry_path("sheets", key, "json"), document)
        writer.add_png(entry_path("sheets", key, "png"), png_bytes)
    sound_formats = {}
    sound_keys = sorted_keys(built["sounds"])
    jobs = [(built["sounds"][key][0], PLAYBACK_RATE) for key in sound_keys]
    for index, (key, encoded) in enumerate(zip(sound_keys, vorbis.encode_all(jobs, SOUND_QUALITY)), start=1):
        progress.report("encode sounds", index, len(sound_keys))
        info = built["sounds"][key][1]
        writer.add_bytes(entry_path("sounds", key, "ogg"), encoded, compress=False)
        format_key = sound.format_key(info)
        sound_formats[format_key] = sound_formats.get(format_key, 0) + 1
    for key in sorted_keys(built["fonts"]):
        document, png_bytes = resource_export.font_entries(built["fonts"][key])
        writer.add_json(entry_path("fonts", key, "json"), document)
        writer.add_png(entry_path("fonts", key, "png"), png_bytes)
    writer.add_json("data/tables.json", built["tables"])
    counts = {
        "palettes": len(built["palettes"]),
        "backgrounds": len(built["backgrounds"]),
        "sheets": len(built["sheets"]),
        "sounds": len(built["sounds"]),
        "fonts": len(built["fonts"]),
        "texts": len(built["texts"]),
        "tables": 1,
        "sound_formats": dict(sorted(sound_formats.items())),
    }
    writer.add_json(
        "manifest.json",
        {
            "format_version": pack_writer.VORBIS_FORMAT_VERSION,
            "sound_encoding": vorbis.describe(SOUND_QUALITY),
            "game_id": GAME_ID,
            "title": TITLE,
            "retail_version_text": retail_version_text(built["texts"]),
            "retail_hashes": fingerprint.hash_files(loaded["file_bytes"]),
            "counts": counts,
            "containers": loaded["containers"],
        },
    )
    writer.close()
    return counts


def catalog_palette_hint(sheet_key):
    return CATALOG_PALETTE_HINTS.get(sheet_key.split(":")[0])


def extract(retail_path, pack_path, catalog_dir):
    loaded = load(retail_path)
    built = build(loaded)
    os.makedirs(os.path.dirname(os.path.abspath(pack_path)), exist_ok=True)
    counts = write_pack(pack_path, loaded, built)
    if catalog_dir is not None:
        catalog.write(catalog_dir, built, catalog_palette_hint)
    print(f"wrote {pack_path}: {counts}")
    return counts


def main(arguments):
    if len(arguments) != 3:
        print(
            "usage: python -m pipeline.games.rr2.extract <retail_path> <pack_path> <catalog_dir>",
            file=sys.stderr,
        )
        return 2
    retail_path, pack_path, catalog_dir = arguments
    extract(retail_path, pack_path, catalog_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
