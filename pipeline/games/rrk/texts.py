import re

NUL = 0
ALLOWED_CONTROLS = (0x09, 0x0A, 0x0D)
PLACEHOLDER = re.compile(rb"%(?P<flags>[-+ #0]*)(?P<width>\d*)(?P<conversion>[a-zA-Z%])")
CONVERSIONS = b"sd%"
STRING_ROOT = "String"
STRING_KIND = "STR"


class TextFormatError(ValueError):
    pass


def terminated_buffer(payload):
    return payload + bytes([NUL])


def c_string(payload):
    buffer = terminated_buffer(payload)
    return buffer[: buffer.index(NUL)]


def placeholders(raw):
    found = []
    position = 0
    while True:
        position = raw.find(b"%", position)
        if position < 0:
            return found
        match = PLACEHOLDER.match(raw, position)
        if match is None or match.group("conversion") not in CONVERSIONS:
            raise TextFormatError(f"unsupported placeholder at byte {position}")
        if match.group("conversion") != b"%":
            found.append(match.group("conversion").decode("ascii"))
        position = match.end()


def parse(payload):
    if not payload:
        raise TextFormatError("string stream is empty")
    raw = c_string(payload)
    if len(raw) != len(payload):
        raise TextFormatError("string stream holds a NUL before its end")
    for offset, value in enumerate(raw):
        if value < 0x20 and value not in ALLOWED_CONTROLS:
            raise TextFormatError(f"control byte 0x{value:02x} at byte {offset}")
        if value == 0x7F:
            raise TextFormatError(f"delete byte at byte {offset}")
    return {"text": raw.decode("cp1252", errors="strict"), "placeholders": placeholders(raw), "length": len(raw)}


def decode_all(loaded):
    texts = {}
    for library_name, parsed in loaded["libraries"].items():
        for (kind, resource_id), entry in parsed["resources"].items():
            if kind != STRING_KIND:
                continue
            if entry["descriptor"] is not None:
                raise TextFormatError(f"{library_name} {entry['storage']}: string has a descriptor")
            try:
                texts[f"{library_name}:{resource_id}"] = parse(entry["payload"])
            except (TextFormatError, UnicodeDecodeError) as error:
                raise TextFormatError(f"{library_name} {entry['storage']}: {error}") from error
    return texts


def format_text(entry, values):
    if len(values) != len(entry["placeholders"]):
        raise TextFormatError("value count does not match the placeholders")
    pieces = entry["text"].split("%%")
    remaining = list(values)
    rebuilt = []
    for piece in pieces:
        rebuilt.append(re.sub(r"%[-+ #0]*\d*[sd]", lambda match: str(remaining.pop(0)), piece))
    return "%".join(rebuilt)
