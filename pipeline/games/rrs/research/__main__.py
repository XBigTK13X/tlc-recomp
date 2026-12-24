import json
import os
import sys

from pipeline.games.rrs import extract, fingerprint
from pipeline.games.rrs.research import class_index, links, regions, resource_references, retail_layout, scene_map
from pipeline.tlc.pe_image import PeImage
from pipeline.tlc.research import decomp_source, machine_scan

OUTPUT_FILES = (
    "resource_references.md",
    "scene_map.md",
    "hotspot_tables.md",
    "class_index.md",
)


def function_sizes(decomp_dir):
    with open(decomp_source.index_path(decomp_dir, retail_layout.DECOMP_PREFIX), "r", encoding="utf-8") as file_handle:
        return {int(entry["address"], 16): entry["size"] for entry in json.load(file_handle)}


def run(retail_path, decomp_dir, output_dir):
    loaded = extract.load(retail_path)
    image = PeImage(loaded["file_bytes"][fingerprint.EXECUTABLE])
    source = decomp_source.DecompSource(decomp_dir, retail_layout.DECOMP_PREFIX)
    classes = class_index.load(decomp_dir, retail_layout.DECOMP_PREFIX)
    scanner = machine_scan.CodeScanner(image, source.functions, retail_layout)
    link_map = links.LinkMap(scanner, function_sizes(decomp_dir), classes)
    units = scene_map.build_units(scanner, link_map)
    owners = scene_map.owners_by_function(units)
    references = resource_references.References(source, scanner, link_map, loaded, units)
    os.makedirs(output_dir, exist_ok=True)
    resource_path, scene_path, region_path, class_path = [os.path.join(output_dir, name) for name in OUTPUT_FILES]
    total = len(OUTPUT_FILES)
    print(f"outputs 1/{total}: {resource_path}", flush=True)
    reference_counts = references.write(resource_path)
    print(f"outputs 2/{total}: {scene_path}", flush=True)
    scene_counts = scene_map.write(scene_path, source, scanner, link_map, units, references)
    print(f"outputs 3/{total}: {region_path}", flush=True)
    region_counts = regions.write(region_path, source, scanner, units, references)
    print(f"outputs 4/{total}: {class_path}", flush=True)
    class_counts = class_index.write(class_path, source, retail_layout, classes, owners)
    return {
        "units": units,
        "destinations": {unit.name: scene_map.destinations(scanner, unit, owners) for unit in units},
        "links": link_map.links,
        "all_references": references,
        "references": reference_counts,
        "scenes": scene_counts,
        "regions": region_counts,
        "classes": class_counts,
    }


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrs.research <retail_path> <decomp_dir> <output_dir>", file=sys.stderr)
        return 2
    retail_path, decomp_dir, output_dir = arguments
    if not os.path.isdir(decomp_dir):
        print(f"{decomp_dir}: decomp directory not found (run tools/decomp.sh first)", file=sys.stderr)
        return 2
    result = run(retail_path, decomp_dir, output_dir)
    print(f"scenes {len(result['units'])}, {result['scenes']}")
    print(f"references {result['references']}, movies not reached {result['all_references'].unreached_movies()}")
    print(f"regions {result['regions']}")
    print(f"classes {result['classes']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
