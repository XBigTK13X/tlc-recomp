import os
import sys

from PIL import Image

COVER_EXTENSION = ".cover"
SOURCE_EXTENSIONS = (".jpeg", ".jpg", ".png")
COVER_MAXIMUM_SIZE = (500, 500)
COVER_QUALITY = 90


def default_cover_directory(portal_directory):
    return os.path.join(os.path.dirname(portal_directory), "airef", "cover")


def cover_source(cover_directory, game_id):
    for extension in SOURCE_EXTENSIONS:
        source_path = os.path.join(cover_directory, game_id + extension)
        if os.path.isfile(source_path):
            return source_path
    return ""


def write_cover(source_path, cover_path):
    with Image.open(source_path) as source:
        cover = source.convert("RGB")
    cover.thumbnail(COVER_MAXIMUM_SIZE, Image.Resampling.LANCZOS)
    cover.save(cover_path, format="JPEG", quality=COVER_QUALITY)


def sync_covers(cover_directory, output_directory, game_ids):
    covered = []
    for game_id in sorted(game_ids):
        source_path = cover_source(cover_directory, game_id)
        if source_path == "":
            continue
        write_cover(source_path, os.path.join(output_directory, game_id + COVER_EXTENSION))
        covered.append(game_id)
    kept_file_names = {game_id + COVER_EXTENSION for game_id in covered}
    for file_name in os.listdir(output_directory):
        if file_name.endswith(COVER_EXTENSION) and file_name not in kept_file_names:
            os.remove(os.path.join(output_directory, file_name))
    for index, game_id in enumerate(covered, start=1):
        print(f"[{index}/{len(covered)}] launcher cover {game_id}")
    return covered


def main(arguments):
    from pipeline import build_portal

    if len(arguments) != 1:
        print("usage: python -m pipeline.launcher_covers <retail_output_directory>", file=sys.stderr)
        return 2
    output_directory = os.path.abspath(arguments[0])
    game_ids = build_portal.read_registry_game_ids(output_directory)
    if game_ids is None:
        print(f"no {build_portal.REGISTRY_FILE_NAME} in {output_directory}", file=sys.stderr)
        return 1
    sync_covers(default_cover_directory(os.path.dirname(output_directory)), output_directory, game_ids)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
