import os

PACK_ENTRY = "fonts/text.ttf"
TRUE_TYPE_SIGNATURES = (b"\x00\x01\x00\x00", b"true", b"OTTO")


class FontError(ValueError):
    pass


def read(font_path):
    if not font_path:
        raise FontError("build.json has no font_path for rrk: set it to a TrueType serif font such as Times New Roman")
    if not os.path.isfile(font_path):
        raise FontError(f"font_path {font_path} does not exist: set rrk font_path in build.json to a TrueType serif font")
    with open(font_path, "rb") as file_handle:
        data = file_handle.read()
    if data[:4] not in TRUE_TYPE_SIGNATURES:
        raise FontError(f"font_path {font_path} is not a TrueType or OpenType font")
    return data
