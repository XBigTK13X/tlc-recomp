import json
import os
import re
import struct

CLASS_NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_:<>, *]*$")
HEADER_LINE = re.compile(r"(\* Function: \S+ @ ([0-9a-fA-F]+)\n)(?: \* RTTI: [^\n]*\n)?")
NAME_LIMIT = 4


class Image:
    def __init__(self, path):
        with open(path, "rb") as handle:
            self.data = handle.read()
        header = struct.unpack_from("<I", self.data, 0x3C)[0]
        section_count = struct.unpack_from("<H", self.data, header + 6)[0]
        base = struct.unpack_from("<I", self.data, header + 0x34)[0]
        table = header + 24 + struct.unpack_from("<H", self.data, header + 20)[0]
        self.sections = {}
        for ii in range(section_count):
            name, _, address, size, raw = struct.unpack_from("<8sIIII", self.data, table + ii * 40)
            self.sections[name.rstrip(b"\0").decode()] = (base + address, size, raw)

    def offset_of(self, address, length):
        for start, size, raw in self.sections.values():
            if start <= address <= start + size - length:
                return raw + address - start
        return None

    def read(self, layout, address):
        offset = self.offset_of(address, struct.calcsize(layout))
        if offset is None:
            return None
        return struct.unpack_from(layout, self.data, offset)[0]

    def class_name(self, type_address):
        size = self.read("<I", type_address)
        mask = self.read("<H", type_address + 4)
        name_offset = self.read("<H", type_address + 6)
        if size is None or size > 0x100000 or not mask or not mask & 1 or name_offset is None:
            return None
        offset = self.offset_of(type_address + name_offset, 1)
        if offset is None:
            return None
        end = self.data.find(b"\0", offset)
        name = self.data[offset:end].decode("latin-1")
        return name if CLASS_NAME.match(name) else None


def find_vtables(image, function_starts):
    code_start, code_size, code_raw = image.sections["CODE"]
    data_start, data_size, _ = image.sections["DATA"]
    references = {}
    for offset in range(code_raw, code_raw + code_size - 3):
        value = struct.unpack_from("<I", image.data, offset)[0]
        if data_start <= value < data_start + data_size:
            references.setdefault(value, []).append(code_start + offset - code_raw)
    vtables = []
    for address in sorted(references):
        type_address = image.read("<I", address - 12)
        name = image.class_name(type_address) if type_address else None
        if name is None:
            continue
        methods = []
        while image.read("<I", address + 4 * len(methods)) in function_starts:
            methods.append(image.read("<I", address + 4 * len(methods)))
        vtables.append({"class": name, "address": address, "methods": methods, "references": references[address]})
    return vtables


def containing_function(spans, address):
    for start, size in spans:
        if start <= address < start + size:
            return start
    return None


def summarize(names):
    listed = ", ".join(names[:NAME_LIMIT])
    if len(names) > NAME_LIMIT:
        listed += f" (+{len(names) - NAME_LIMIT} more)"
    return listed


def annotate(executable, decomp_dir, file_prefix):
    with open(os.path.join(decomp_dir, f"{file_prefix}_index.json"), encoding="utf-8") as handle:
        index_entries = json.load(handle)
    spans = [(int(entry["address"], 16), entry["size"]) for entry in index_entries]
    image = Image(executable)
    vtables = find_vtables(image, {start for start, _ in spans})
    methods = {}
    users = {}
    for vtable in vtables:
        for slot, method in enumerate(vtable["methods"]):
            methods.setdefault(method, {})[f"{vtable['class']}::v{slot}"] = None
        for reference in vtable["references"]:
            start = containing_function(spans, reference)
            if start is not None:
                users.setdefault(start, {})[vtable["class"]] = None

    def header(match):
        address = int(match.group(2), 16)
        parts = []
        if address in methods:
            parts.append("method " + summarize(list(methods[address])))
        if address in users:
            parts.append("uses vtable of " + summarize(list(users[address])))
        if not parts:
            return match.group(1)
        return match.group(1) + " * RTTI: " + "; ".join(parts) + "\n"

    decompiled_path = os.path.join(decomp_dir, f"{file_prefix}_decompiled.c")
    with open(decompiled_path, encoding="utf-8") as handle:
        decompiled = handle.read()
    with open(decompiled_path, "w", encoding="utf-8") as handle:
        handle.write(HEADER_LINE.sub(header, decompiled))
    with open(os.path.join(decomp_dir, f"{file_prefix}_classes.json"), "w", encoding="utf-8") as handle:
        json.dump(vtables, handle, indent=1)
    class_count = len({vtable["class"] for vtable in vtables})
    print(
        f"Borland RTTI: {class_count} classes, {len(vtables)} vtables, "
        f"{len(methods)} virtual methods, {len(users)} functions using a vtable"
    )
