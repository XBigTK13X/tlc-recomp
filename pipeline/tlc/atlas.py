MAX_ATLAS_WIDTH = 2048
PADDING = 1


class AtlasError(ValueError):
    pass


def pack(sizes, max_width=MAX_ATLAS_WIDTH):
    if not sizes:
        return 1, 1, []
    widest = max(width for width, _ in sizes)
    if widest + 2 * PADDING > max_width:
        raise AtlasError(f"cel width {widest} does not fit an atlas of width {max_width}")
    total_width = sum(width + PADDING for width, _ in sizes) + PADDING
    atlas_width = min(max_width, total_width)
    order = sorted(range(len(sizes)), key=lambda index: (-sizes[index][1], -sizes[index][0], index))
    positions = [None] * len(sizes)
    cursor_x = PADDING
    shelf_y = PADDING
    shelf_height = 0
    for index in order:
        width, height = sizes[index]
        if cursor_x + width + PADDING > atlas_width:
            shelf_y += shelf_height + PADDING
            cursor_x = PADDING
            shelf_height = 0
        positions[index] = (cursor_x, shelf_y)
        cursor_x += width + PADDING
        shelf_height = max(shelf_height, height)
    atlas_height = shelf_y + shelf_height + PADDING
    return atlas_width, atlas_height, positions


def compose(atlas_width, atlas_height, cels, positions):
    values = bytearray(atlas_width * atlas_height)
    alpha = bytearray(atlas_width * atlas_height)
    for cel, (origin_x, origin_y) in zip(cels, positions):
        width = cel["width"]
        for row in range(cel["height"]):
            target = (origin_y + row) * atlas_width + origin_x
            source = row * width
            values[target : target + width] = cel["indices"][source : source + width]
            alpha[target : target + width] = cel["alpha"][source : source + width]
    return bytes(values), bytes(alpha)


def extract_region(atlas_width, plane, origin_x, origin_y, width, height):
    rows = []
    for row in range(height):
        start = (origin_y + row) * atlas_width + origin_x
        rows.append(plane[start : start + width])
    return b"".join(rows)
