import os
import struct


def read_ne_resources(file_path):
    resources = {}
    with open(file_path, "rb") as file_handle:
        dos_header = file_handle.read(64)
        if len(dos_header) < 64 or dos_header[:2] != b"MZ":
            return None

        ne_offset = struct.unpack("<I", dos_header[60:64])[0]
        file_handle.seek(ne_offset)
        ne_header = file_handle.read(64)
        if len(ne_header) < 64 or ne_header[:2] != b"NE":
            return None

        res_table_rel, resident_names_rel = struct.unpack("<HH", ne_header[36:40])
        if res_table_rel == 0 or res_table_rel >= resident_names_rel:
            return {}

        res_table_abs = ne_offset + res_table_rel
        file_handle.seek(res_table_abs)
        align_bytes = file_handle.read(2)
        if len(align_bytes) < 2:
            return {}
        align_shift = struct.unpack("<H", align_bytes)[0]

        while True:
            type_id_bytes = file_handle.read(2)
            if len(type_id_bytes) < 2:
                break
            type_id = struct.unpack("<H", type_id_bytes)[0]
            if type_id == 0:
                break

            header_tail = file_handle.read(6)
            if len(header_tail) < 6:
                break
            count = struct.unpack("<H", header_tail[:2])[0]
            clean_type = type_id & 0x7FFF
            resources[clean_type] = []

            for ii in range(count):
                entry_bytes = file_handle.read(12)
                if len(entry_bytes) < 12:
                    break
                offset_units, length_units, flags, res_id_raw, unused = struct.unpack(
                    "<HHHH4s", entry_bytes
                )
                real_offset = offset_units << align_shift
                real_size = length_units << align_shift
                clean_id = res_id_raw & 0x7FFF

                cur_pos = file_handle.tell()
                file_handle.seek(real_offset)
                blob = file_handle.read(real_size)
                file_handle.seek(cur_pos)

                resources[clean_type].append((clean_id, blob))

    return resources


def parse_nametable(blob):
    pos = 0
    mapping = {}
    while pos + 6 <= len(blob):
        rec_len = struct.unpack("<H", blob[pos : pos + 2])[0]
        if rec_len == 0 or pos + rec_len > len(blob):
            break
        res_type, res_id = struct.unpack("<HH", blob[pos + 2 : pos + 6])
        clean_type = res_type & 0x7FFF
        clean_id = res_id & 0x7FFF
        name_bytes = blob[pos + 6 : pos + rec_len].split(b"\x00", 1)[0]
        type_name = name_bytes.decode("ascii", errors="replace")
        mapping[(clean_type, clean_id)] = type_name
        pos += rec_len
    return mapping


def find_game_dir(input_path):
    if os.path.isfile(os.path.join(input_path, "RR1_256.DLL")):
        return input_path
    nested_dir = os.path.join(input_path, "RR1CDWIN")
    if os.path.isfile(os.path.join(nested_dir, "RR1_256.DLL")):
        return nested_dir
    for root_dir, dir_names, file_names in os.walk(input_path):
        dir_names.sort()
        for file_name in file_names:
            if file_name.upper() == "RR1_256.DLL":
                return root_dir
    return input_path
