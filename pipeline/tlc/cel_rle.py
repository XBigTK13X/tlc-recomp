SKIP_CODE = 0x00
RUN_CODE = 0xFF
KNOWN_COMPRESSION_TYPES = (1, 4)


class CelFormatError(ValueError):
    pass


def decode(stream, width, height):
    expected = width * height
    indices = bytearray()
    alpha = bytearray()
    cursor = 0
    length = len(stream)
    while len(indices) < expected:
        column = len(indices) % width
        if cursor >= length:
            raise CelFormatError(f"stream ended after {len(indices)} of {expected} pixels")
        control = stream[cursor]
        if control == SKIP_CODE:
            if cursor + 2 > length:
                raise CelFormatError("skip run truncated")
            count = stream[cursor + 1]
            _check_row(column, count, width)
            indices.extend(bytes(count))
            alpha.extend(bytes(count))
            cursor += 2
        elif control == RUN_CODE:
            if cursor + 3 > length:
                raise CelFormatError("color run truncated")
            color = stream[cursor + 1]
            count = stream[cursor + 2]
            _check_row(column, count, width)
            indices.extend(bytes((color,)) * count)
            alpha.extend(b"\xff" * count)
            cursor += 3
        else:
            if cursor + 1 + control > length:
                raise CelFormatError("literal run truncated")
            _check_row(column, control, width)
            indices.extend(stream[cursor + 1 : cursor + 1 + control])
            alpha.extend(b"\xff" * control)
            cursor += 1 + control
    if len(indices) != expected:
        raise CelFormatError(f"stream decoded to {len(indices)} pixels, expected {expected}")
    return bytes(indices), bytes(alpha), cursor


def _check_row(column, count, width):
    if column + count > width:
        raise CelFormatError(f"run of {count} at column {column} crosses the row edge of width {width}")
