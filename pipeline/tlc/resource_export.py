from pipeline.tlc import atlas, png_writer


def sheet_entries(sheet):
    sizes = [(cel["width"], cel["height"]) for cel in sheet["cels"]]
    atlas_width, atlas_height, positions = atlas.pack(sizes)
    values, alpha = atlas.compose(atlas_width, atlas_height, sheet["cels"], positions)
    document = {
        "track_count": sheet["track_count"],
        "cel_count": sheet["cel_count"],
        "meta": sheet["meta"],
        "tracks": sheet["tracks"],
        "cels": [
            {
                "width": cel["width"],
                "height": cel["height"],
                "atlas_x": position[0],
                "atlas_y": position[1],
                "compression_type": cel["compression_type"],
            }
            for cel, position in zip(sheet["cels"], positions)
        ],
        "atlas_width": atlas_width,
        "atlas_height": atlas_height,
        "event_bounds": sheet["event_bounds"],
        "uses_absolute_coordinates": sheet["uses_absolute_coordinates"],
    }
    return document, png_writer.encode_la8(atlas_width, atlas_height, values, alpha)


def font_entries(font):
    document = {
        "metrics": font["metrics"],
        "atlas_width": font["atlas_width"],
        "atlas_height": font["atlas_height"],
        "glyphs": font["glyphs"],
    }
    return document, png_writer.encode_l8(font["atlas_width"], font["atlas_height"], font["atlas"])


def background_png(background):
    return png_writer.encode_l8(background["width"], background["height"], background["indices"])
