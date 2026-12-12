import os

from pipeline.tlc import catalog, progress


def catalog_rows(built):
    rows = []
    for key in sorted(built["palettes"], key=catalog.sort_key):
        rows.append([key, "RRGB", "256 colors", "", "", "", "", "", ""])
    for key in sorted(built["backgrounds"], key=catalog.sort_key):
        parsed = built["backgrounds"][key]
        rows.append([key, "GGGG", f"{parsed['width']}x{parsed['height']}", "", "", "", "", "", ""])
    for key in sorted(built["sheets"], key=catalog.sort_key):
        sheet = built["sheets"][key]
        if sheet["cels"]:
            summary = catalog.sheet_summary(sheet)
        else:
            summary = {"dimensions": "no cels", "tracks": str(sheet["track_count"]), "events": "", "opcodes": "", "callbacks": "", "absolute": ""}
        rows.append(
            [key, "GGGG", summary["dimensions"], summary["tracks"], summary["events"], summary["opcodes"], summary["callbacks"], summary["absolute"], ""]
        )
    for key in sorted(built["sounds"], key=catalog.sort_key):
        parsed = built["sounds"][key]
        frames = len(parsed["pcm"]) // (parsed["bits"] // 8)
        name = f"{parsed['rate']} Hz {parsed['bits']}-bit {parsed['channels']}ch"
        rows.append([key, "WAVX", name, "", "", "", "", "", f"{round(frames * 1000 / parsed['rate'])} ms"])
    for key in sorted(built["fonts"], key=catalog.sort_key):
        metrics = built["fonts"][key]["metrics"]
        rows.append([key, "FNT_", f"{metrics['rect_width']}x{metrics['rect_height']}", "", "", "", "", "", ""])
    for key in sorted(built["texts"], key=catalog.sort_key):
        rows.append([key, "TTTT", built["texts"][key]["shape"], "", "", "", "", "", ""])
    for key in sorted(built["phrases"], key=catalog.sort_key):
        rows.append([key, "FFFF", f"{len(built['phrases'][key])} phrases", "", "", "", "", "", ""])
    for key in sorted(built["sound_banks"], key=catalog.sort_key):
        rows.append([key, "SNDB", f"{len(built['sound_banks'][key])} sounds", "", "", "", "", "", ""])
    return rows


def write(catalog_dir, built):
    sheets_dir = os.path.join(catalog_dir, "sheets")
    backgrounds_dir = os.path.join(catalog_dir, "backgrounds")
    os.makedirs(sheets_dir, exist_ok=True)
    os.makedirs(backgrounds_dir, exist_ok=True)
    catalog.write_markdown(os.path.join(catalog_dir, "catalog.md"), catalog_rows(built))
    palettes = built["palettes"]
    palette_key = sorted(palettes, key=catalog.sort_key)[0]
    background_keys = sorted(built["backgrounds"], key=catalog.sort_key)
    for index, key in enumerate(background_keys, start=1):
        progress.report("catalog backgrounds", index, len(background_keys))
        parsed = built["backgrounds"][key]
        image = catalog.indexed_image(parsed["width"], parsed["height"], parsed["indices"], None, palettes[palette_key])
        image.convert("RGB").save(os.path.join(backgrounds_dir, f"{key.replace(':', '_')}.png"))
    sheet_keys = sorted((key for key in built["sheets"] if built["sheets"][key]["cels"]), key=catalog.sort_key)
    for index, key in enumerate(sheet_keys, start=1):
        progress.report("catalog sheets", index, len(sheet_keys))
        image = catalog.contact_sheet(built["sheets"][key], [palette_key], palettes)
        image.save(os.path.join(sheets_dir, f"{key.replace(':', '_')}.png"))
