import json
import os
import re
import sys


def collect_godot_references(godot_dir):
    used_numbers = set()
    used_paths = set()
    num_pattern = re.compile(r"\b(\d{2,5})\b")
    path_pattern = re.compile(r"['\"]([^'\"]+\.(?:png|wav|json|tscn))['\"]")

    for root_dir, dir_names, file_names in os.walk(godot_dir):
        dir_names[:] = [name for name in dir_names if not name.startswith(".")]
        for file_name in file_names:
            ext = os.path.splitext(file_name)[1].lower()
            if ext not in (".gd", ".tscn", ".tres"):
                continue
            full_path = os.path.join(root_dir, file_name)
            with open(full_path, "r", encoding="utf-8", errors="replace") as handle:
                content = handle.read()
            for match in num_pattern.findall(content):
                used_numbers.add(int(match))
            for match in path_pattern.findall(content):
                used_paths.add(match.replace("\\", "/"))

    return used_numbers, used_paths


def find_decomp_callers(decomp_c_path, target_ids):
    with open(decomp_c_path, "r", encoding="utf-8") as handle:
        full_c = handle.read()

    blocks = re.split(r"(?=/\* =+\n \* Function: )", full_c)
    id_to_funcs = {res_id: [] for res_id in target_ids}

    for block in blocks:
        header_match = re.search(r"\* Function: (\S+) @ (\S+)", block)
        if not header_match:
            continue
        func_name = header_match.group(1)
        for res_id in target_ids:
            if re.search(rf"\b{res_id}\b", block):
                id_to_funcs[res_id].append(func_name)

    return {str(key): vals for key, vals in id_to_funcs.items() if vals}


def main():
    if len(sys.argv) < 3:
        print(
            "Usage: uv run tools/audit_unused.py <extracted_assets_dir> <godot_project_dir>"
        )
        sys.exit(1)

    assets_dir = sys.argv[1]
    godot_dir = sys.argv[2]

    manifest_path = os.path.join(assets_dir, "manifest.json")
    with open(manifest_path, "r", encoding="utf-8") as handle:
        manifest = json.load(handle)

    used_numbers, used_paths = collect_godot_references(godot_dir)

    missing_backgrounds = []
    for item in manifest.get("backgrounds", []):
        rel_file = item["file"].replace("\\", "/")
        if item["res_id"] not in used_numbers and rel_file not in used_paths:
            missing_backgrounds.append(item)

    missing_sprites = {}
    all_missing_sprite_ids = set()
    for item in manifest.get("sprites", []):
        src = item["source"]
        res_id = item["res_id"]
        rel_manifest = item["manifest"].replace("\\", "/")
        if res_id not in used_numbers and rel_manifest not in used_paths:
            missing_sprites.setdefault(src, []).append(
                {
                    "res_id": res_id,
                    "cel_count": item["cel_count"],
                    "manifest": rel_manifest,
                }
            )
            all_missing_sprite_ids.add(res_id)

    missing_audio = {}
    for item in manifest.get("audio", []):
        src = item["source"]
        res_id = item["res_id"]
        rel_file = item["file"].replace("\\", "/")
        if res_id not in used_numbers and rel_file not in used_paths:
            missing_audio.setdefault(src, []).append(res_id)

    decomp_c_path = os.path.join("work", "decomp", "rr32_decompiled.c")
    decomp_xrefs = {}
    if os.path.isfile(decomp_c_path):
        target_ids = all_missing_sprite_ids | {
            item["res_id"] for item in missing_backgrounds
        }
        decomp_xrefs = find_decomp_callers(decomp_c_path, target_ids)

    report = {
        "summary": {
            "missing_backgrounds": len(missing_backgrounds),
            "missing_sprite_sheets_by_dll": {
                key: len(val) for key, val in missing_sprites.items()
            },
            "missing_audio_by_dll": {
                key: len(val) for key, val in missing_audio.items()
            },
        },
        "missing_backgrounds": missing_backgrounds,
        "missing_sprites": missing_sprites,
        "missing_audio": missing_audio,
        "decomp_function_xrefs": decomp_xrefs,
    }

    os.makedirs("work", exist_ok=True)
    out_path = os.path.join("work", "missing_assets_report.json")
    with open(out_path, "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2)

    print(json.dumps(report["summary"], indent=2))
    print(f"Wrote {out_path}")


if __name__ == "__main__":
    main()
