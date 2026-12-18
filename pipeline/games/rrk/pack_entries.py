from pipeline.games.rrk import graphics, table_readers
from pipeline.tlc import atlas, png_writer

OPAQUE = 255
LOW_STATIC_COLORS = (
    (0x80, 0x00, 0x00),
    (0x00, 0x80, 0x00),
    (0x80, 0x80, 0x00),
    (0x00, 0x00, 0x80),
    (0x80, 0x00, 0x80),
    (0x00, 0x80, 0x80),
    (0xC0, 0xC0, 0xC0),
    (0xC0, 0xDC, 0xC0),
    (0xA6, 0xCA, 0xF0),
)
HIGH_STATIC_COLORS = (
    (0xFF, 0xFB, 0xF0),
    (0xA0, 0xA0, 0xA4),
    (0x80, 0x80, 0x80),
    (0xFF, 0x00, 0x00),
    (0x00, 0xFF, 0x00),
    (0xFF, 0xFF, 0x00),
    (0x00, 0x00, 0xFF),
    (0xFF, 0x00, 0xFF),
    (0x00, 0xFF, 0xFF),
)
LOW_STATIC_FIRST_SLOT = 1
HIGH_STATIC_FIRST_SLOT = 246


def display_palette(palette):
    realized = bytearray(graphics.runtime_palette(palette))
    for first_slot, colors in ((LOW_STATIC_FIRST_SLOT, LOW_STATIC_COLORS), (HIGH_STATIC_FIRST_SLOT, HIGH_STATIC_COLORS)):
        for offset, color in enumerate(colors):
            start = (first_slot + offset) * 3
            realized[start : start + 3] = bytes(color)
    return bytes(realized)


def palette_colors(palette_bytes):
    return [tuple(palette_bytes[index * 3 : index * 3 + 3]) for index in range(graphics.PALETTE_SIZE)]


def cel_alpha(indices, transparent_index):
    return bytes(0 if value == transparent_index else OPAQUE for value in indices)


def background_png(backdrop):
    return png_writer.encode_l8(backdrop.width, backdrop.height, backdrop.indices)


def event_sound_key(loaded, library_name, event):
    if event.kind != 0 or loaded is None:
        return ""
    try:
        return table_readers.resource_key(loaded, library_name, event.name)
    except table_readers.DataTableError:
        return ""


def sequence_document(sequence, loaded=None, library_name=""):
    return {
        "name": sequence.name,
        "mode": sequence.mode,
        "placements": [
            {"frame": placement.frame_index, "x": placement.x, "y": placement.y, "extra_delay": placement.extra_delay, "flip": placement.flip}
            for placement in sequence.placements
        ],
        "events": [
            {"frame": event.frame, "kind": event.kind, "name": event.name, "value": event.value, "sound": event_sound_key(loaded, library_name, event)}
            for event in sequence.events
        ],
    }


def animation_entries(animation, loaded=None, library_name=""):
    sizes = [(frame.width, frame.height) for frame in animation.frames]
    atlas_width, atlas_height, positions = atlas.pack(sizes)
    transparent_index = animation.transparent_index()
    cels = [{"width": frame.width, "height": frame.height, "indices": frame.pixels, "alpha": cel_alpha(frame.pixels, transparent_index)} for frame in animation.frames]
    values, alpha = atlas.compose(atlas_width, atlas_height, cels, positions)
    descriptor = animation.descriptor
    document = {
        "name": descriptor.name,
        "alias": descriptor.alias,
        "header": list(descriptor.header.values),
        "frame_time": descriptor.header.frame_time,
        "loop": descriptor.header.loop,
        "rewind": descriptor.header.rewind,
        "anchor": descriptor.header.anchor,
        "cel_count": len(cels),
        "cels": [
            {"width": cel["width"], "height": cel["height"], "atlas_x": position[0], "atlas_y": position[1]}
            for cel, position in zip(cels, positions)
        ],
        "atlas_width": atlas_width,
        "atlas_height": atlas_height,
        "transparent_index": transparent_index,
        "sequences": [sequence_document(sequence, loaded, library_name) for sequence in descriptor.sequences],
    }
    return document, png_writer.encode_la8(atlas_width, atlas_height, values, alpha), cels
