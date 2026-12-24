import os
import sys

from pipeline.games.rrf import extract, fingerprint
from pipeline.games.rrf.research import regions, resource_references, retail_layout, scene_map
from pipeline.tlc.pe_image import PeImage
from pipeline.tlc.research import decomp_source, machine_scan

OUTPUT_FILES = (
    "resource_references.md",
    "scene_map.md",
    "hotspot_tables.md",
)


def run(retail_path, decomp_dir, output_dir):
    loaded = extract.load(retail_path)
    image = PeImage(loaded["file_bytes"][fingerprint.EXECUTABLE])
    source = decomp_source.DecompSource(decomp_dir, retail_layout.DECOMP_PREFIX)
    scanner = machine_scan.CodeScanner(image, source.functions, retail_layout)
    units = scene_map.build_units(source, scanner)
    owners = scene_map.owners_by_function(units)
    references = resource_references.References(source, scanner, loaded["entries"], owners)
    os.makedirs(output_dir, exist_ok=True)
    resource_path, scene_path, hotspot_path = [os.path.join(output_dir, name) for name in OUTPUT_FILES]
    total = len(OUTPUT_FILES)
    print(f"outputs 1/{total}: {resource_path}", flush=True)
    reference_counts = references.write(resource_path)
    print(f"outputs 2/{total}: {scene_path}", flush=True)
    scene_counts = scene_map.write(scene_path, source, scanner, units, owners, references)
    print(f"outputs 3/{total}: {hotspot_path}", flush=True)
    region_counts = regions.write(hotspot_path, source, scanner, units, owners, references.lines)
    return {
        "units": units,
        "destinations": scene_map.destinations(scanner),
        "references": reference_counts,
        "unreached_ids": references.unreached_ids,
        "unreached_movies": references.unreached_movies(),
        "used_ids": references.used,
        "scenes": scene_counts,
        "regions": region_counts,
    }


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrf.research <retail_path> <decomp_dir> <output_dir>", file=sys.stderr)
        return 2
    retail_path, decomp_dir, output_dir = arguments
    if not os.path.isdir(decomp_dir):
        print(f"{decomp_dir}: decomp directory not found (run tools/decomp.sh first)", file=sys.stderr)
        return 2
    result = run(retail_path, decomp_dir, output_dir)
    print(f"units {len(result['units'])}, {result['scenes']}")
    print(f"references {result['references']}, movies not reached {result['unreached_movies']}")
    print(f"regions {result['regions']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
