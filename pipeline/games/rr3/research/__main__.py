import os
import sys

from pipeline.games.rr3 import fingerprint, resource_directory
from pipeline.games.rr3.research import retail_layout, scene_map
from pipeline.tlc.pe_image import PeImage
from pipeline.tlc.research import decomp_source, hotspot_tables, resource_index, resource_references

OUTPUT_FILES = (
    "resource_references.md",
    "scene_map.md",
    "hotspot_tables.md",
)


def directory_resources(executable_bytes):
    resources = {}
    for type_name, resource_id, container_file in resource_directory.read(executable_bytes):
        name = os.path.splitext(container_file)[0].upper()
        resources.setdefault(type_name, {})[f"{name}:{resource_id}"] = b""
    return resources


def run(retail_path, decomp_dir, output_dir):
    source_files = fingerprint.open_source(retail_path)
    executable_bytes = fingerprint.read_required(source_files)[fingerprint.EXECUTABLE]
    image = PeImage(executable_bytes)
    index = resource_index.ResourceIndex(directory_resources(executable_bytes))
    source = decomp_source.DecompSource(decomp_dir, retail_layout.DECOMP_PREFIX)
    loaders = resource_index.find_loaders(source, image, retail_layout)
    os.makedirs(output_dir, exist_ok=True)
    resource_path, scene_path, hotspot_path = [os.path.join(output_dir, name) for name in OUTPUT_FILES]
    total = len(OUTPUT_FILES)
    print(f"outputs 1/{total}: {scene_path}", flush=True)
    scenes = scene_map.write(scene_path, source, retail_layout, index, loaders)
    print(f"outputs 2/{total}: {resource_path}", flush=True)
    resource_references.write(resource_path, source, retail_layout, index, loaders, {})
    print(f"outputs 3/{total}: {hotspot_path}", flush=True)
    hotspots = hotspot_tables.write(hotspot_path, source, retail_layout, {}, scenes["owners"], image)
    return {"loaders": loaders, "scenes": scenes, "hotspots": hotspots}


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rr3.research <retail_path> <decomp_dir> <output_dir>", file=sys.stderr)
        return 2
    retail_path, decomp_dir, output_dir = arguments
    if not os.path.isdir(decomp_dir):
        print(f"{decomp_dir}: decomp directory not found (run tools/decomp.sh first)", file=sys.stderr)
        return 2
    run(retail_path, decomp_dir, output_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
