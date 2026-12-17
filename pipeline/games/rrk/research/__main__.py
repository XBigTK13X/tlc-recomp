import os
import sys

from pipeline.games.rrk import extract, fingerprint
from pipeline.games.rrk.research import activity_map, code_scan, name_references, regions, retail_layout
from pipeline.tlc.pe_image import PeImage
from pipeline.tlc.research import decomp_source

OUTPUT_FILES = (
    "resource_references.md",
    "scene_map.md",
    "hotspot_tables.md",
)


def run(retail_path, decomp_dir, output_dir):
    loaded = extract.load(retail_path)
    image = PeImage(loaded["file_bytes"][fingerprint.relative_path(fingerprint.EXECUTABLE)])
    source = decomp_source.DecompSource(decomp_dir, retail_layout.DECOMP_PREFIX)
    scanner = code_scan.CodeScanner(image, source.functions, retail_layout)
    library_names = list(loaded["libraries"])
    units = activity_map.build_units(image, scanner)
    os.makedirs(output_dir, exist_ok=True)
    resource_path, activity_path, hotspot_path = [os.path.join(output_dir, name) for name in OUTPUT_FILES]
    total = len(OUTPUT_FILES)
    print(f"outputs 1/{total}: {activity_path}", flush=True)
    activities = activity_map.write(activity_path, source, scanner, units, library_names)
    print(f"outputs 2/{total}: {resource_path}", flush=True)
    references = name_references.write(resource_path, source, scanner, loaded["libraries"], activities["owners"])
    print(f"outputs 3/{total}: {hotspot_path}", flush=True)
    hotspots = regions.write(hotspot_path, source, scanner, units, activities["owners"])
    return {
        "units": units,
        "unreached": activity_map.unreached_libraries(units, library_names),
        "orphans": len(activities["orphans"]),
        "references": references,
        "hotspots": hotspots,
    }


def main(arguments):
    if len(arguments) != 3:
        print("usage: python -m pipeline.games.rrk.research <retail_path> <decomp_dir> <output_dir>", file=sys.stderr)
        return 2
    retail_path, decomp_dir, output_dir = arguments
    if not os.path.isdir(decomp_dir):
        print(f"{decomp_dir}: decomp directory not found (run tools/decomp.sh first)", file=sys.stderr)
        return 2
    result = run(retail_path, decomp_dir, output_dir)
    print(f"activities {len(result['units'])}, not reached {result['unreached']}, functions in none {result['orphans']}")
    print(f"references {result['references']}, hotspots {result['hotspots']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
