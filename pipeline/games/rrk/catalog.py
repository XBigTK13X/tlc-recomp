import os

from pipeline.games.rrk import pack_entries
from pipeline.tlc import catalog, progress


def split_key(key):
    parts = key.split(":")
    return parts[-2], int(parts[-1])


def group_by_library(rows):
    groups = {}
    for library_name, resource_id, row in rows:
        groups.setdefault(library_name, []).append((resource_id, row))
    return groups


def catalog_rows(built):
    rows = []
    for key, backdrop in built["backdrops"].items():
        library_name, resource_id = split_key(key)
        rows.append((library_name, resource_id, ["BCK", key, f"{backdrop.width}x{backdrop.height}", ""]))
    for key, animation in built["animations"].items():
        library_name, resource_id = split_key(key)
        kind = key.split(":")[0]
        header = animation.descriptor.header
        sequences = ", ".join(sequence.name for sequence in animation.descriptor.sequences[:6])
        rows.append((library_name, resource_id, [kind, key, f"{len(animation.frames)} cels, {header.width}x{header.height}", sequences]))
    for key, clip in built["clips"].items():
        library_name, resource_id = split_key(key)
        rows.append((library_name, resource_id, ["SND", key, f"{clip.playback_rate} Hz {clip.bits}-bit {clip.channels}ch", f"{clip.duration_ms} ms"]))
    for key, entry in built["texts"].items():
        library_name, resource_id = split_key(key)
        rows.append((library_name, resource_id, ["STR", key, f"{entry['length']} chars", ""]))
    return rows


def write_key_lists(catalog_dir, built):
    groups = group_by_library(catalog_rows(built))
    lines = ["# Resource Catalog", ""]
    for library_name in sorted(groups, key=str.lower):
        lines.append(f"## {library_name}")
        lines.append("")
        lines.append(catalog.table_row(["kind", "key", "shape", "detail"]))
        lines.append(catalog.table_row(["---"] * 4))
        for _, row in sorted(groups[library_name], key=lambda item: (item[1], item[0] if isinstance(item[0], str) else "")):
            lines.append(catalog.table_row(row))
        lines.append("")
    with open(os.path.join(catalog_dir, "catalog.md"), "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))


def write(catalog_dir, built):
    backgrounds_dir = os.path.join(catalog_dir, "backgrounds")
    sheets_dir = os.path.join(catalog_dir, "sheets")
    os.makedirs(backgrounds_dir, exist_ok=True)
    os.makedirs(sheets_dir, exist_ok=True)
    write_key_lists(catalog_dir, built)
    backdrop_keys = sorted(built["backdrops"], key=split_key)
    for index, key in enumerate(backdrop_keys, start=1):
        progress.report("catalog backgrounds", index, len(backdrop_keys))
        backdrop = built["backdrops"][key]
        colors = pack_entries.palette_colors(pack_entries.display_palette(backdrop.palette))
        image = catalog.indexed_image(backdrop.width, backdrop.height, backdrop.indices, None, colors).convert("RGB")
        image.save(os.path.join(backgrounds_dir, key.replace(":", "_") + ".png"))
    animation_keys = sorted(built["animations"], key=lambda key: (split_key(key), key))
    for index, key in enumerate(animation_keys, start=1):
        progress.report("catalog sheets", index, len(animation_keys))
        cels = built["cels"][key]
        if not cels:
            continue
        animation = built["animations"][key]
        colors = pack_entries.palette_colors(pack_entries.display_palette(animation.palette))
        image = catalog.contact_sheet({"cels": cels}, ["own"], {"own": colors})
        image.save(os.path.join(sheets_dir, key.replace(":", "_") + ".png"))
