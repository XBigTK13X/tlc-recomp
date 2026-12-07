import os
import sys

from pipeline.games.rr2 import extract, fingerprint
from pipeline.games.rr2.research import retail_layout
from pipeline.tlc.research import (
    cutscene_scripts,
    decomp_source,
    hotspot_tables,
    resource_index,
    resource_references,
    screen_tables,
)
from pipeline.tlc.pe_image import PeImage

OUTPUT_FILES = (
    "resource_references.md",
    "screen_tables.md",
    "cutscene_scripts.md",
    "hotspot_tables.md",
)


def run(retail_path, decomp_dir, output_dir):
    loaded = extract.load(retail_path)
    image = PeImage(loaded["file_bytes"][fingerprint.EXECUTABLE])
    index = resource_index.ResourceIndex(loaded["resources"], retail_layout.CONTAINER_SEARCH_ORDER)
    source = decomp_source.DecompSource(decomp_dir, retail_layout.DECOMP_PREFIX)
    loaders = resource_index.find_loaders(source, image, retail_layout)
    os.makedirs(output_dir, exist_ok=True)
    resource_path, screen_path, cutscene_path, hotspot_path = [os.path.join(output_dir, name) for name in OUTPUT_FILES]
    total = len(OUTPUT_FILES)
    print(f"outputs 1/{total}: {cutscene_path}", flush=True)
    cutscene_targets = cutscene_scripts.write(cutscene_path, source, image, retail_layout, index)
    print(f"outputs 2/{total}: {resource_path}", flush=True)
    cutscene_uses = cutscene_scripts.resource_uses(image, retail_layout, cutscene_targets)
    resource_references.write(resource_path, source, retail_layout, index, loaders, cutscene_uses)
    print(f"outputs 3/{total}: {screen_path}", flush=True)
    tables = screen_tables.write(screen_path, source, image, retail_layout, index, loaders, cutscene_targets)
    print(f"outputs 4/{total}: {hotspot_path}", flush=True)
    hotspot_tables.write(hotspot_path, source, retail_layout, tables)
    return {"loaders": loaders, "tables": tables, "cutscenes": cutscene_targets}


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rr2.research <retail_path> <decomp_dir> <output_dir>", file=sys.stderr)
        return 2
    retail_path, decomp_dir, output_dir = arguments
    if not os.path.isdir(decomp_dir):
        print(f"{decomp_dir}: decomp directory not found (run tools/decomp.sh first)", file=sys.stderr)
        return 2
    run(retail_path, decomp_dir, output_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
