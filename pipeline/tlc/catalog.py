import os

from PIL import Image, ImageDraw

from pipeline.tlc import palette, progress

MAX_SHEET_WIDTH = 1600
CEL_GAP = 6
LABEL_HEIGHT = 12
BAND_HEADER_HEIGHT = 16
CHECKER_SIZE = 8
CHECKER_COLORS = ((200, 200, 200), (235, 235, 235))
BACKGROUND_COLOR = (255, 0, 255)


def container_of(key):
    return key.split(":")[0]


def numeric_id(key):
    return int(key.split(":")[1])


def sort_key(key):
    return (container_of(key), numeric_id(key))


def candidate_palettes(sheet_key, palettes, palette_hint):
    if palette_hint is not None:
        hinted = palette_hint(sheet_key)
        if hinted:
            return hinted
    same_container = sorted((key for key in palettes if container_of(key) == container_of(sheet_key)), key=sort_key)
    if same_container:
        return same_container
    return sorted(palettes, key=sort_key)


def indexed_image(width, height, indices, alpha, colors):
    image = Image.frombytes("P", (width, height), bytes(indices))
    image.putpalette(palette.to_bytes(colors))
    rgba = image.convert("RGBA")
    if alpha is not None:
        rgba.putalpha(Image.frombytes("L", (width, height), bytes(alpha)))
    return rgba


def checker(width, height):
    image = Image.new("RGB", (width, height), CHECKER_COLORS[0])
    draw = ImageDraw.Draw(image)
    for row in range(0, height, CHECKER_SIZE):
        for column in range(0, width, CHECKER_SIZE):
            if (row // CHECKER_SIZE + column // CHECKER_SIZE) % 2:
                draw.rectangle([column, row, column + CHECKER_SIZE - 1, row + CHECKER_SIZE - 1], fill=CHECKER_COLORS[1])
    return image


def layout_cels(cels):
    positions = []
    cursor_x = CEL_GAP
    cursor_y = BAND_HEADER_HEIGHT
    row_height = 0
    width_used = 0
    for cel in cels:
        if cursor_x + cel["width"] + CEL_GAP > MAX_SHEET_WIDTH and cursor_x > CEL_GAP:
            cursor_x = CEL_GAP
            cursor_y += row_height + LABEL_HEIGHT + CEL_GAP
            row_height = 0
        positions.append((cursor_x, cursor_y + LABEL_HEIGHT))
        cursor_x += cel["width"] + CEL_GAP
        width_used = max(width_used, cursor_x)
        row_height = max(row_height, cel["height"])
    band_height = cursor_y + row_height + LABEL_HEIGHT + CEL_GAP
    return max(width_used, 200), band_height, positions


def contact_sheet(sheet, palette_keys, palettes):
    band_width, band_height, positions = layout_cels(sheet["cels"])
    image = Image.new("RGB", (band_width, band_height * len(palette_keys)), BACKGROUND_COLOR)
    draw = ImageDraw.Draw(image)
    for band_index, palette_key in enumerate(palette_keys):
        band_top = band_index * band_height
        draw.rectangle([0, band_top, band_width, band_top + BAND_HEADER_HEIGHT - 2], fill=(0, 0, 0))
        draw.text((4, band_top + 2), f"palette {palette_key}", fill=(255, 255, 255))
        for cel_index, (cel, (origin_x, origin_y)) in enumerate(zip(sheet["cels"], positions)):
            top = band_top + origin_y
            draw.text((origin_x, top - LABEL_HEIGHT), str(cel_index), fill=(0, 0, 0))
            tile = checker(cel["width"], cel["height"])
            sprite = indexed_image(cel["width"], cel["height"], cel["indices"], cel["alpha"], palettes[palette_key])
            tile.paste(sprite, (0, 0), sprite)
            image.paste(tile, (origin_x, top))
    return image


def sheet_summary(sheet):
    codes = [event["code"] for events in sheet["tracks"] for event in events]
    opcodes = sorted({code for code in codes if -500 < code < 0}, reverse=True)
    callbacks = sorted({code for code in codes if code <= -500}, reverse=True)
    widest = max(cel["width"] for cel in sheet["cels"])
    tallest = max(cel["height"] for cel in sheet["cels"])
    return {
        "dimensions": f"{sheet['cel_count']} cels, max {widest}x{tallest}",
        "tracks": str(sheet["track_count"]),
        "events": str(len(codes)),
        "opcodes": " ".join(str(code) for code in opcodes),
        "callbacks": " ".join(str(code) for code in callbacks),
        "absolute": "yes" if sheet["uses_absolute_coordinates"] else "no",
    }


def table_row(cells):
    return "| " + " | ".join(cells) + " |"


def catalog_rows(built):
    rows = []
    for key in sorted(built["palettes"], key=sort_key):
        rows.append([key, "RRGB", "256 colors", "", "", "", "", "", ""])
    for key in sorted(built["backgrounds"], key=sort_key):
        parsed = built["backgrounds"][key]
        rows.append([key, "PMAP", f"{parsed['width']}x{parsed['height']}", "", "", "", "", "", ""])
    for key in sorted(built["sheets"], key=sort_key):
        summary = sheet_summary(built["sheets"][key])
        rows.append(
            [key, "ASEQ", summary["dimensions"], summary["tracks"], summary["events"], summary["opcodes"], summary["callbacks"], summary["absolute"], ""]
        )
    for key in sorted(built["sounds"], key=sort_key):
        info = built["sounds"][key][1]
        rows.append([key, "SND", f"{info['rate']} Hz {info['bits']}-bit {info['channels']}ch", "", "", "", "", "", f"{info['duration_ms']} ms"])
    for key in sorted(built["fonts"], key=sort_key):
        metrics = built["fonts"][key]["metrics"]
        rows.append([key, "NFNT", f"{metrics['rect_width']}x{metrics['rect_height']}", "", "", "", "", "", ""])
    for key in sorted(built["texts"], key=sort_key):
        rows.append([key, "TEXT", f"{len(built['texts'][key])} chars", "", "", "", "", "", ""])
    return rows


def write_markdown(path, rows):
    header = ["key", "type", "dimensions", "tracks", "events", "opcodes used", "callback codes", "absolute hint", "sound duration"]
    lines = ["# Resource Catalog", "", table_row(header), table_row(["---"] * len(header))]
    lines.extend(table_row(row) for row in rows)
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines) + "\n")


def write(catalog_dir, built, palette_hint=None):
    sheets_dir = os.path.join(catalog_dir, "sheets")
    backgrounds_dir = os.path.join(catalog_dir, "backgrounds")
    os.makedirs(sheets_dir, exist_ok=True)
    os.makedirs(backgrounds_dir, exist_ok=True)
    write_markdown(os.path.join(catalog_dir, "catalog.md"), catalog_rows(built))
    palettes = built["palettes"]
    background_keys = sorted(built["backgrounds"], key=sort_key)
    for index, key in enumerate(background_keys, start=1):
        progress.report("catalog backgrounds", index, len(background_keys))
        parsed = built["backgrounds"][key]
        palette_key = key if key in palettes else candidate_palettes(key, palettes, palette_hint)[0]
        image = indexed_image(parsed["width"], parsed["height"], parsed["indices"], None, palettes[palette_key]).convert("RGB")
        image.save(os.path.join(backgrounds_dir, f"{numeric_id(key)}.png"))
    sheet_keys = sorted(built["sheets"], key=sort_key)
    for index, key in enumerate(sheet_keys, start=1):
        progress.report("catalog sheets", index, len(sheet_keys))
        palette_keys = candidate_palettes(key, palettes, palette_hint)
        image = contact_sheet(built["sheets"][key], palette_keys, palettes)
        image.save(os.path.join(sheets_dir, f"{key.replace(':', '_')}.png"))
