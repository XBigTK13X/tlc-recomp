import struct


class PeFormatError(ValueError):
    pass


class PeImage:
    def __init__(self, data):
        if len(data) < 64 or data[:2] != b"MZ":
            raise PeFormatError("not an MZ executable")
        pe_offset = struct.unpack_from("<I", data, 0x3C)[0]
        if data[pe_offset : pe_offset + 4] != b"PE\x00\x00":
            raise PeFormatError("no PE header")
        section_count = struct.unpack_from("<H", data, pe_offset + 6)[0]
        optional_header_size = struct.unpack_from("<H", data, pe_offset + 20)[0]
        self.data = data
        self.image_base = struct.unpack_from("<I", data, pe_offset + 24 + 28)[0]
        self.sections = []
        table_offset = pe_offset + 24 + optional_header_size
        for ii in range(section_count):
            entry = table_offset + ii * 40
            name = data[entry : entry + 8].rstrip(b"\x00").decode("ascii")
            virtual_size, virtual_address, raw_size, raw_pointer = struct.unpack_from("<IIII", data, entry + 8)
            self.sections.append(
                {
                    "name": name,
                    "start_va": self.image_base + virtual_address,
                    "virtual_size": virtual_size,
                    "raw_size": raw_size,
                    "raw_pointer": raw_pointer,
                }
            )

    @classmethod
    def read(cls, path):
        with open(path, "rb") as file_handle:
            return cls(file_handle.read())

    def section(self, name):
        for section in self.sections:
            if section["name"] == name:
                return section
        raise PeFormatError(f"no section {name}")

    def file_offset(self, virtual_address, length=1):
        for section in self.sections:
            relative = virtual_address - section["start_va"]
            if 0 <= relative and relative + length <= min(section["raw_size"], max(section["virtual_size"], section["raw_size"])):
                return section["raw_pointer"] + relative
        raise PeFormatError(f"virtual address 0x{virtual_address:08X} is not backed by file data")

    def section_of(self, virtual_address):
        for section in self.sections:
            if section["start_va"] <= virtual_address < section["start_va"] + max(section["virtual_size"], section["raw_size"]):
                return section["name"]
        return None

    def read_bytes(self, virtual_address, length):
        offset = self.file_offset(virtual_address, length)
        return self.data[offset : offset + length]

    def read_u8(self, virtual_address):
        return self.read_bytes(virtual_address, 1)[0]

    def read_u32(self, virtual_address):
        return struct.unpack("<I", self.read_bytes(virtual_address, 4))[0]

    def read_u32_array(self, virtual_address, count):
        return list(struct.unpack(f"<{count}I", self.read_bytes(virtual_address, count * 4)))

    def read_c_string(self, virtual_address, limit=4096):
        offset = self.file_offset(virtual_address)
        end = self.data.index(b"\x00", offset, offset + limit)
        return self.data[offset:end]
