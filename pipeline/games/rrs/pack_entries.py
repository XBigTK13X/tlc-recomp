from pipeline.games.rrs import compositions, palettes, sequences, sounds
from pipeline.games.rrs.research.retail_layout import CURSOR_NORMAL, SCREEN_FILES, STARTUP_FILES
from pipeline.games.rrs.table_readers import resource_key
from pipeline.tlc import palette, progress, resource_export, sound, vorbis

SIGN_IN_PALETTE_KEY = "SIGNIN:30200"
CURSOR_KEY = f"EXE:{CURSOR_NORMAL}"
SKILLWAY_ROOM_PREFIXES = ("SW0", "SW1", "SW2", "SW3")
SOUND_QUALITY = 3


def split_key(key):
    container, resource_id = key.split(":")
    return container, int(resource_id)


def sorted_keys(entries):
    return sorted(entries, key=split_key)


def entry_path(folder, key, extension):
    container, resource_id = key.split(":")
    return f"{folder}/{container}/{resource_id}.{extension}"


def screen_palettes(parsed):
    sign_in_colors = parsed[SIGN_IN_PALETTE_KEY]
    return {
        key: colors if key == SIGN_IN_PALETTE_KEY else palettes.after_sign_in(colors, sign_in_colors)
        for key, colors in parsed.items()
    }


def composition_files(container):
    extra_files = ()
    if container == "WORLD":
        extra_files = SCREEN_FILES["World"]
    elif container.startswith(SKILLWAY_ROOM_PREFIXES):
        extra_files = ("SAMSWSP", "SWDATA")
    return tuple(dict.fromkeys((*STARTUP_FILES, *extra_files, container)))


def composition_document(loaded, key, composition):
    container = key.split(":")[0]
    files = composition_files(container)
    rows = []
    for row in composition["rows"]:
        document = {
            **row,
            "sounds": [{**entry, "key": resource_key(loaded, files, "WAVE", entry["sound"])} for entry in row["sounds"]],
        }
        if row["kind"] in (compositions.SEQUENCE, compositions.SEQUENCE_REGION):
            document["key"] = resource_key(loaded, files, "ASEQ", row["number"])
        rows.append(document)
    backdrop = composition["backdrop"]
    return {
        "backdrop": backdrop,
        "backdrop_key": "" if backdrop is None else resource_key(loaded, (container,), "ASEQ", backdrop),
        "palette_key": "" if backdrop is None else resource_key(loaded, (container,), "RRGB", backdrop),
        "rows": rows,
    }


def sheet_entries(sheet):
    document, png_bytes = resource_export.sheet_entries(sheet)
    document["anchor"] = sheet["anchor"]
    document["frames_per_second"] = sheet["frames_per_second"]
    document["frame_milliseconds"] = sheet["frame_milliseconds"]
    return document, png_bytes


def write_palettes(writer, built):
    for key in sorted_keys(built["palettes"]):
        writer.add_bytes(entry_path("palettes", key, "pal"), palette.to_bytes(built["palettes"][key]), compress=False)


def write_pictures(writer, built):
    keys = sorted_keys(built["sequences"])
    for index, key in enumerate(keys, start=1):
        progress.report("pack pictures", index, len(keys))
        sheet = built["sequences"][key]
        if sequences.is_background(sheet):
            png_bytes = resource_export.background_png(sequences.background(sheet))
            writer.add_png(entry_path("backgrounds", key, "png"), png_bytes)
            continue
        document, png_bytes = sheet_entries(sheet)
        writer.add_json(entry_path("sheets", key, "json"), document, compress=False)
        writer.add_png(entry_path("sheets", key, "png"), png_bytes)


def write_sounds(writer, built):
    keys = sorted_keys(built["sounds"])
    roles = sounds.roles(keys, built["lips"].keys(), built["compositions"].values())
    sound_data = {}
    jobs = [(sound.parse(built["sounds"][key]["riff"]), built["sounds"][key]["rate"]) for key in keys]
    for index, (key, payload) in enumerate(zip(keys, vorbis.encode_all(jobs, SOUND_QUALITY)), start=1):
        progress.report("pack sounds", index, len(keys))
        clip = built["sounds"][key]
        writer.add_bytes(entry_path("sounds", key, "ogg"), payload, compress=False)
        sound_data[key] = {"role": roles[key], "rate": clip["rate"], "duration_ms": clip["duration_ms"]}
    writer.add_json("data/sounds.json", sound_data, compress=False)
    writer.add_json("data/lips.json", {key: record["mouths"] for key, record in built["lips"].items()}, compress=False)


def write_fonts(writer, built):
    for key in sorted_keys(built["fonts"]):
        document, png_bytes = resource_export.font_entries(built["fonts"][key])
        writer.add_json(entry_path("fonts", key, "json"), document, compress=False)
        writer.add_png(entry_path("fonts", key, "png"), png_bytes)


def write_cursor(writer, cursor):
    document = {"width": cursor.width, "height": cursor.height, "hot_spot": list(cursor.hot_spot)}
    writer.add_json(entry_path("cursors", CURSOR_KEY, "json"), document, compress=False)
    writer.add_png(entry_path("cursors", CURSOR_KEY, "png"), cursor.png())


def write_data(writer, loaded, built):
    documents = {
        key: composition_document(loaded, key, built["compositions"][key]) for key in sorted_keys(built["compositions"])
    }
    writer.add_json("data/compositions.json", documents, compress=False)
    writer.add_json("data/texts.json", built["texts"], compress=False)
    writer.add_json("data/tables.json", built["tables"], compress=False)


def counts(built):
    background_count = sum(1 for sheet in built["sequences"].values() if sequences.is_background(sheet))
    return {
        "backgrounds": background_count,
        "palettes": len(built["palettes"]),
        "sheets": len(built["sequences"]) - background_count,
        "compositions": len(built["compositions"]),
        "sounds": len(built["sounds"]),
        "lips": len(built["lips"]),
        "fonts": len(built["fonts"]),
        "texts": len(built["texts"]),
        "cursors": 1,
        "movies": len(built["movies"]),
    }


def write_resources(writer, loaded, built):
    write_palettes(writer, built)
    write_pictures(writer, built)
    write_sounds(writer, built)
    write_fonts(writer, built)
    write_cursor(writer, built["cursor"])
    write_data(writer, loaded, built)
    for stem in sorted(built["movies"]):
        writer.add_bytes(f"movies/{stem}.ogv", built["movies"][stem]["bytes"], compress=False)
