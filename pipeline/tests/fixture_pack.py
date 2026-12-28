import json
import math
import os
import sys

from pipeline.tlc import pack_writer, png_writer, vorbis

FIXTURE_GAME_ID = "fixture"
FIXTURE_TITLE = "Fixture Game"
FIXTURE_CONTAINER = "FIXTURE_256"
FIXTURE_RESOURCE_ID = 1
FIXTURE_BACKGROUND_WIDTH = 64
FIXTURE_BACKGROUND_HEIGHT = 48
FIXTURE_MODULE = "res://testing/fixture/fixture_module.gd"
FIXTURE_TONES = {1: (11025, 11025), 2: (22050, 2048), 3: (22050, 2047), 4: (22050, 110250), 5: (22050, 2205), 6: (11025, 100), 7: (22255, 22255), 8: (22050, 1000), 9: (22050, 0)}
FIXTURE_TONE_QUALITY = 3
FIXTURE_TONE_HERTZ = 440
STALE_GAME_ID = "stale"
ORPHAN_GAME_ID = "orphan"
REGISTRY_BUILT_AT = "2026-12-04T00:00:00Z"


def fixture_palette():
    palette = bytearray()
    for index in range(256):
        palette.extend((index, 255 - index, (index * 7) % 256))
    return bytes(palette)


def fixture_background_indices():
    values = bytearray()
    for row in range(FIXTURE_BACKGROUND_HEIGHT):
        for column in range(FIXTURE_BACKGROUND_WIDTH):
            values.append((row * FIXTURE_BACKGROUND_WIDTH + column) % 256)
    return bytes(values)


def fixture_tone(rate, frames):
    pcm = bytes(round(128 + 64 * math.sin(2 * math.pi * FIXTURE_TONE_HERTZ * ii / rate)) for ii in range(frames))
    return vorbis.encode({"channels": 1, "rate": rate, "bits": 8, "pcm": pcm}, rate, FIXTURE_TONE_QUALITY)


def write_fixture_pack(pack_path, game_id, format_version):
    writer = pack_writer.PackWriter(pack_path)
    writer.add_json(
        "manifest.json",
        {
            "format_version": format_version,
            "game_id": game_id,
            "title": FIXTURE_TITLE,
            "retail_version_text": "synthetic fixture",
            "retail_hashes": {},
            "counts": {"palettes": 1, "backgrounds": 1, "sounds": len(FIXTURE_TONES)},
            "containers": [FIXTURE_CONTAINER],
        },
    )
    writer.add_bytes(f"palettes/{FIXTURE_RESOURCE_ID}.pal", fixture_palette())
    writer.add_png(
        f"backgrounds/{FIXTURE_CONTAINER}/{FIXTURE_RESOURCE_ID}.png",
        png_writer.encode_l8(FIXTURE_BACKGROUND_WIDTH, FIXTURE_BACKGROUND_HEIGHT, fixture_background_indices()),
    )
    for resource_id, (rate, frames) in FIXTURE_TONES.items():
        writer.add_bytes(f"sounds/{FIXTURE_CONTAINER}/{resource_id}.ogg", fixture_tone(rate, frames))
    writer.close()


def registry_entry(game_id, pack_path, module_path):
    return {
        "game_id": game_id,
        "title": FIXTURE_TITLE,
        "pack": pack_path,
        "module": module_path,
        "retail_version_text": "synthetic fixture",
    }


def write_fixture_registry(output_directory):
    os.makedirs(output_directory, exist_ok=True)
    good_pack = os.path.abspath(os.path.join(output_directory, f"{FIXTURE_GAME_ID}.tlczip"))
    stale_pack = os.path.abspath(os.path.join(output_directory, f"{STALE_GAME_ID}.tlczip"))
    planned = [
        (good_pack, FIXTURE_GAME_ID, pack_writer.FORMAT_VERSION),
        (stale_pack, STALE_GAME_ID, pack_writer.FORMAT_VERSION + 1),
    ]
    for index, (pack_path, game_id, format_version) in enumerate(planned, start=1):
        print(f"[{index}/{len(planned)}] {game_id} -> {pack_path}")
        write_fixture_pack(pack_path, game_id, format_version)
    registry = {
        "format_version": 1,
        "built_at": REGISTRY_BUILT_AT,
        "games": [
            registry_entry(FIXTURE_GAME_ID, good_pack, FIXTURE_MODULE),
            registry_entry(STALE_GAME_ID, stale_pack, FIXTURE_MODULE),
            registry_entry(ORPHAN_GAME_ID, good_pack, "res://game/orphan/orphan_module.gd"),
            {"game_id": "", "title": "Broken"},
        ],
    }
    registry_path = os.path.join(output_directory, "registry.json")
    with open(registry_path, "w", encoding="utf-8") as handle:
        json.dump(registry, handle, indent=2)
    return registry_path


def main(arguments):
    if len(arguments) != 1:
        print("usage: python -m pipeline.tests.fixture_pack <output_directory>", file=sys.stderr)
        return 2
    print(write_fixture_registry(arguments[0]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
