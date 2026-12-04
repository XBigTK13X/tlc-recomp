import struct

HEADER_SIZE = 4


class BackgroundFormatError(ValueError):
    pass


def parse(blob):
    if len(blob) < HEADER_SIZE:
        raise BackgroundFormatError("PMAP blob shorter than its header")
    width, height = struct.unpack_from("<HH", blob, 0)
    pixel_count = width * height
    if width == 0 or height == 0:
        raise BackgroundFormatError(f"PMAP has empty size {width}x{height}")
    if HEADER_SIZE + pixel_count > len(blob):
        raise BackgroundFormatError(f"PMAP {width}x{height} needs {pixel_count} bytes, blob has {len(blob) - HEADER_SIZE}")
    return {"width": width, "height": height, "indices": bytes(blob[HEADER_SIZE : HEADER_SIZE + pixel_count])}
