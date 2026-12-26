import os

from pipeline.games.rrs import pack_entries, sequences
from pipeline.tlc import catalog, progress

DEFAULT_PALETTE_KEY = "WORLD:2020"
SKILLWAY_DATA_PALETTE_KEY = "SW01:5100"


def palette_key_for(key, palette_keys):
    if key in palette_keys:
        return key
    container = key.split(":")[0]
    own = [candidate for candidate in pack_entries.sorted_keys(palette_keys) if candidate.split(":")[0] == container]
    if own:
        return own[0]
    return SKILLWAY_DATA_PALETTE_KEY if container == "SWDATA" else DEFAULT_PALETTE_KEY


def detail_rows(built):
    rows = []
    for key, sheet in built["sequences"].items():
        kind = "background" if sequences.is_background(sheet) else "sheet"
        rows.append((key, kind, f"{sheet['cel_count']} cels, {len(sheet['tracks'][0])} events, {sheet['frames_per_second']} fps"))
    for key in built["palettes"]:
        rows.append((key, "palette", "256 colors"))
    for key, composition in built["compositions"].items():
        rows.append((key, "composition", f"{len(composition['rows'])} rows, backdrop {composition['backdrop']}"))
    for key, clip in built["sounds"].items():
        rows.append((key, "sound", f"{clip['rate']} Hz, {clip['duration_ms']} ms"))
    for key, record in built["lips"].items():
        rows.append((key, "lips", f"{len(record['mouths'])} rows"))
    for key, font in built["fonts"].items():
        rows.append((key, "font", f"height {font['atlas_height']}"))
    for key, text in built["texts"].items():
        rows.append((key, "text", text.get("shape", text.get("kind", ""))))
    return rows


def write_key_lists(catalog_dir, built):
    directory = os.path.join(catalog_dir, "keys")
    os.makedirs(directory, exist_ok=True)
    groups = {}
    for key, kind, detail in detail_rows(built):
        container, resource_id = pack_entries.split_key(key)
        groups.setdefault(container, []).append((kind, resource_id, key, detail))
    for container, rows in groups.items():
        lines = [f"# {container}", "", catalog.table_row(["kind", "key", "detail"]), catalog.table_row(["---"] * 3)]
        lines.extend(catalog.table_row([kind, key, detail]) for kind, _, key, detail in sorted(rows))
        with open(os.path.join(directory, f"{container}.md"), "w", encoding="utf-8") as file_handle:
            file_handle.write("\n".join(lines) + "\n")


def write(catalog_dir, built):
    backgrounds_dir = os.path.join(catalog_dir, "backgrounds")
    sheets_dir = os.path.join(catalog_dir, "sheets")
    os.makedirs(backgrounds_dir, exist_ok=True)
    os.makedirs(sheets_dir, exist_ok=True)
    write_key_lists(catalog_dir, built)
    colors = built["palettes"]
    keys = pack_entries.sorted_keys(built["sequences"])
    for index, key in enumerate(keys, start=1):
        progress.report("catalog pictures", index, len(keys))
        sheet = built["sequences"][key]
        palette_key = palette_key_for(key, colors.keys())
        file_name = key.replace(":", "_") + ".png"
        if sequences.is_background(sheet):
            cel = sheet["cels"][0]
            image = catalog.indexed_image(cel["width"], cel["height"], cel["indices"], None, colors[palette_key])
            image.convert("RGB").save(os.path.join(backgrounds_dir, file_name))
            continue
        catalog.contact_sheet(sheet, [palette_key], colors).save(os.path.join(sheets_dir, file_name))
