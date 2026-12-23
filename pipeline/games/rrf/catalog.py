import os

from pipeline.games.rrf import pack_entries, pictures, sheets
from pipeline.tlc import catalog, progress

BLOCK_SIZE = 100
OWN_PALETTE = "screen"


def block_of(key):
    if not key[:1].isdigit():
        return key.split(":")[0]
    number = int(key.split("_")[0])
    return f"{number - number % BLOCK_SIZE:05d}"


def catalog_rows(built):
    rows = []
    for key in built["palettes"]:
        rows.append((key, "palette", "256 colors", ""))
    for key, picture in built["pictures"].items():
        rows.append((key, "picture", f"{picture.width}x{picture.height}", ""))
    for key, animation in built["animations"].items():
        detail = "backdrop" if sheets.is_backdrop(animation) else f"{len(animation.sounds)} sounds"
        rows.append((key, "animation", f"{len(animation.cels)} cels, {len(animation.frames)} frames", detail))
    for key, character in built["characters"].items():
        rows.append((key, "character", f"{len(character.parts)} parts", ", ".join(pose.name for pose in character.poses)))
    for key in built["clips"]:
        detail = "with track" if key in built["tracks"] else ""
        rows.append((key, "sound", f"{built['durations'][key]:.0f} ms", detail))
    for key in built["tracks"].keys() - built["clips"].keys():
        rows.append((key, "track", "", ""))
    for key, font in built["fonts"].items():
        rows.append((key, "font", f"height {font['atlas_height']}", ""))
    for key, text in built["texts"].items():
        rows.append((key, "text", f"{len(text)} chars", ""))
    for key, records in built["passages"].items():
        rows.append((key, "passage_table", f"{len(records)} records", ""))
    for key, cursor in built["cursors"].items():
        rows.append((key, "cursor", f"{cursor.width}x{cursor.height}", f"hot spot {cursor.hot_spot}"))
    return rows


def write_key_lists(catalog_dir, rows):
    blocks = {}
    for row in rows:
        blocks.setdefault(block_of(row[0]), []).append(row)
    lines = ["# Resource Catalog", ""]
    for block in sorted(blocks):
        lines += [f"## {block}", "", catalog.table_row(["key", "kind", "shape", "detail"]), catalog.table_row(["---"] * 4)]
        for key, kind, shape, detail in sorted(blocks[block], key=lambda row: (len(row[0]), row[0], row[1])):
            lines.append(catalog.table_row([key, kind, shape, detail.replace("|", "/")]))
        lines.append("")
    with open(os.path.join(catalog_dir, "catalog.md"), "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))


def palette_colors(built, key):
    palette_id = pictures.palette_id(int(key), [int(known) for known in built["palettes"]])
    if palette_id is None:
        palette_id = min(int(known) for known in built["palettes"])
    payload = built["palettes"][str(palette_id)]
    return [tuple(payload[index : index + 3]) for index in range(0, len(payload), 3)]


def save_background(directory, built, key, picture):
    image = catalog.indexed_image(picture.width, picture.height, picture.indices, None, palette_colors(built, key))
    image.convert("RGB").save(os.path.join(directory, key + ".png"))


def cels_of(built, key):
    if key in built["animations"]:
        return built["animations"][key].cels
    poses = built["characters"][key].poses
    return [cel for pose in poses for animation in pose.animations if animation for cel in animation.cels]


def write(catalog_dir, built):
    backgrounds_dir = os.path.join(catalog_dir, "backgrounds")
    sheets_dir = os.path.join(catalog_dir, "sheets")
    cursors_dir = os.path.join(catalog_dir, "cursors")
    for directory in (backgrounds_dir, sheets_dir, cursors_dir):
        os.makedirs(directory, exist_ok=True)
    write_key_lists(catalog_dir, catalog_rows(built))
    for key, picture in pack_entries.steps("catalog pictures", built["pictures"]):
        save_background(backgrounds_dir, built, key, picture)
    for key, animation in pack_entries.steps("catalog backgrounds", built["animations"]):
        if sheets.is_backdrop(animation):
            save_background(backgrounds_dir, built, key, animation.cels[0])
    drawn = sorted(built["animations"].keys() | built["characters"].keys(), key=int)
    for index, key in enumerate(drawn, start=1):
        progress.report("catalog sheets", index, len(drawn))
        cels = [
            {"width": cel.width, "height": cel.height, "indices": cel.indices, "alpha": cel.alpha()}
            for cel in cels_of(built, key)
            if cel.width
        ]
        if not cels or (key in built["animations"] and sheets.is_backdrop(built["animations"][key])):
            continue
        image = catalog.contact_sheet({"cels": cels}, [OWN_PALETTE], {OWN_PALETTE: palette_colors(built, key)})
        image.save(os.path.join(sheets_dir, key + ".png"))
    for key, cursor in built["cursors"].items():
        with open(os.path.join(cursors_dir, key.replace(":", "_") + ".png"), "wb") as file_handle:
            file_handle.write(cursor.png())
