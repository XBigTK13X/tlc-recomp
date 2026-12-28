from pipeline.games.rrf import animations, entries, fonts, passages, pictures, sheets, sounds, texts
from pipeline.tlc import png_writer, progress, vorbis

SOUND_QUALITY = 3


def sorted_keys(found):
    return sorted(found, key=lambda key: (len(key), key))


def steps(label, found):
    keys = sorted_keys(found)
    for index, key in enumerate(keys, start=1):
        progress.report(label, index, len(keys))
        yield key, found[key]


def decode(resources):
    built = {
        "palettes": {
            key: bytes(value for color in entries.read_palette(payload) for value in color)
            for key, payload in resources["palette"].items()
        },
        "pictures": {},
        "animations": {},
        "characters": {},
        "clips": {},
        "tracks": {},
        "durations": {},
    }
    for key, payload in steps("decode pictures", resources["picture"]):
        built["pictures"][key] = pictures.decode(payload)
    for key, payload in steps("decode animations", resources["animation"]):
        built["animations"][key] = animations.decode_animation(payload)
    for key, payload in steps("decode characters", resources["character"]):
        built["characters"][key] = animations.decode_character(payload)
    for key, payload in steps("decode sounds", resources["sound"]):
        built["clips"][key] = sounds.decode_sound(payload)
        built["durations"][key] = built["clips"][key].duration_ms
    for key, payload in steps("decode speech", resources["speech"]):
        speech = sounds.decode_speech(payload)
        built["clips"][key] = speech.clip
        built["durations"][key] = speech.duration_ms
        if speech.track is not None:
            built["tracks"][key] = speech.track
    for key, payload in resources["track"].items():
        built["tracks"][key] = sounds.decode_track(payload)
    for key, animation in built["animations"].items():
        for index, payload in enumerate(animation.sounds):
            sound_key = embedded_sound_key(key, index)
            built["clips"][sound_key] = sounds.decode_sound(payload)
            built["durations"][sound_key] = built["clips"][sound_key].duration_ms
    built["fonts"] = {key: fonts.decode(payload) for key, payload in resources["font"].items()}
    built["texts"] = {key: payload.decode(texts.ENCODING) for key, payload in resources["text"].items()}
    built["passages"] = {key: passages.decode(payload) for key, payload in resources["passage_table"].items()}
    return built


def embedded_sound_key(animation_key, index):
    return f"{animation_key}_{index}"


def screen_palettes(built):
    palette_ids = [int(key) for key in built["palettes"]]
    chosen = {}
    for kind in ("pictures", "animations", "characters"):
        for key in built[kind]:
            palette_id = pictures.palette_id(int(key), palette_ids)
            chosen[key] = None if palette_id is None else str(palette_id)
    return chosen


def write_background(writer, key, picture):
    writer.add_png(f"backgrounds/{key}.png", png_writer.encode_l8(picture.width, picture.height, picture.indices))


def write_sheet(writer, name, description, png_bytes):
    writer.add_json(f"sheets/{name}.json", description, compress=False)
    writer.add_png(f"sheets/{name}.png", png_bytes)


def write_pictures(writer, built, counts):
    for key, payload in built["palettes"].items():
        writer.add_bytes(f"palettes/{key}.pal", payload, compress=False)
    counts["palettes"] = len(built["palettes"])
    for key, picture in built["pictures"].items():
        write_background(writer, key, picture)
        counts["backgrounds"] += 1
    for key, animation in steps("pack animations", built["animations"]):
        backdrop = sheets.is_backdrop(animation)
        if backdrop:
            write_background(writer, key, animation.cels[0])
            counts["backgrounds"] += 1
        if not backdrop or sheets.has_holes(animation.cels[0]):
            sound_keys = [embedded_sound_key(key, index) for index in range(len(animation.sounds))]
            write_sheet(writer, key, *sheets.animation_sheet(animation, sound_keys))
            counts["sheets"] += 1
    for key, character in steps("pack characters", built["characters"]):
        write_sheet(writer, key, *sheets.character_sheet(character))
        counts["characters"] += 1


def track_document(track):
    if isinstance(track, sounds.AnimationTrack):
        return {"frames": list(track.frames)}
    return {"poses": list(track.poses), "parts": [list(part) for part in track.parts]}


def passage_document(passage):
    return {
        "text": passage.raw.decode("latin-1"),
        "choices": [{"word": choice.word, "verdicts": list(choice.verdicts)} for choice in passage.choices],
    }


def write_sounds(writer, built, counts):
    keys = sorted_keys(built["clips"])
    jobs = [(sounds.to_pcm(built["clips"][key]), sounds.SAMPLE_RATE) for key in keys]
    for index, (key, payload) in enumerate(zip(keys, vorbis.encode_all(jobs, SOUND_QUALITY)), start=1):
        progress.report("pack sounds", index, len(keys))
        writer.add_bytes(f"sounds/{key}.ogg", payload, compress=False)
    counts["sounds"] = len(built["clips"])
    counts["tracks"] = len(built["tracks"])
    writer.add_json("data/sounds.json", {key: {"duration_ms": value} for key, value in built["durations"].items()}, compress=False)
    writer.add_json("data/tracks.json", {key: track_document(track) for key, track in built["tracks"].items()}, compress=False)


def write_fonts(writer, built, counts):
    for key, font in built["fonts"].items():
        description = {name: value for name, value in font.items() if name != "atlas"}
        writer.add_json(f"fonts/{key}.json", description, compress=False)
        writer.add_png(f"fonts/{key}.png", png_writer.encode_l8(font["atlas_width"], font["atlas_height"], font["atlas"]))
    counts["fonts"] = len(built["fonts"])


def write_cursors(writer, built, counts):
    for key, cursor in built["cursors"].items():
        name = key.replace(":", "/")
        description = {"width": cursor.width, "height": cursor.height, "hot_spot": list(cursor.hot_spot)}
        writer.add_json(f"cursors/{name}.json", description, compress=False)
        writer.add_png(f"cursors/{name}.png", cursor.png())
    counts["cursors"] = len(built["cursors"])


def write_data(writer, built, tables, counts):
    writer.add_json("data/palettes.json", screen_palettes(built), compress=False)
    writer.add_json("data/tables.json", tables, compress=False)
    writer.add_json(
        "data/texts.json",
        {key: {"text": text, "length": len(text)} for key, text in built["texts"].items()},
        compress=False,
    )
    writer.add_json(
        "data/passages.json",
        {key: [[passage_document(passage) for passage in record] for record in records] for key, records in built["passages"].items()},
        compress=False,
    )
    counts["texts"] = len(built["texts"])
    counts["passage_tables"] = len(built["passages"])


def write(writer, built, tables):
    counts = {"backgrounds": 0, "sheets": 0, "characters": 0}
    write_pictures(writer, built, counts)
    write_sounds(writer, built, counts)
    write_fonts(writer, built, counts)
    write_cursors(writer, built, counts)
    write_data(writer, built, tables, counts)
    return counts
