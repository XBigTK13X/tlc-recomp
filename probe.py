import os
import struct
import sys


DEFAULT_ISO_DIR = "/mnt/mint/med/game/edu/The Learning Company/Reader Rabbit/RR 1/Reader Rabbit 1 Deluxe (1994)"


def inspect_rr32(exe_path):
    with open(exe_path, "rb") as file_handle:
        data = file_handle.read()

    pe_offset = struct.unpack("<I", data[60:64])[0]
    num_sections = struct.unpack("<H", data[pe_offset + 6 : pe_offset + 8])[0]
    opt_hdr_size = struct.unpack("<H", data[pe_offset + 20 : pe_offset + 22])[0]
    sec_table_off = pe_offset + 24 + opt_hdr_size

    sections = {}
    for ii in range(num_sections):
        sec_off = sec_table_off + ii * 40
        sec_name = (
            data[sec_off : sec_off + 8]
            .rstrip(b"\x00")
            .decode("ascii", errors="replace")
        )
        virt_size, virt_addr, raw_size, raw_ptr = struct.unpack(
            "<IIII", data[sec_off + 8 : sec_off + 24]
        )
        sections[sec_name] = (virt_addr, raw_ptr, raw_size)

    data_va, data_ptr, data_size = sections["DATA"]
    data_blob = data[data_ptr : data_ptr + data_size]
    strings = []
    cur = bytearray()
    for byte in data_blob:
        if 32 <= byte <= 126:
            cur.append(byte)
        else:
            if len(cur) >= 4:
                strings.append(cur.decode("ascii"))
            cur.clear()

    print(f"RR32.EXE DATA strings ({len(strings)} total), sample:")
    for item in strings[:60]:
        print(f"  {item}")

    rsrc_va, rsrc_ptr, rsrc_size = sections[".rsrc"]
    rsrc_blob = data[rsrc_ptr : rsrc_ptr + rsrc_size]
    num_named, num_id = struct.unpack("<HH", rsrc_blob[12:16])
    print(f"\nRR32.EXE .rsrc root entries: named={num_named}, id={num_id}")
    for ii in range(num_named + num_id):
        entry_off = 16 + ii * 8
        name_or_id, sub_off = struct.unpack("<II", rsrc_blob[entry_off : entry_off + 8])
        print(
            f"  type_id={name_or_id & 0x7FFFFFFF}, offset={hex(sub_off & 0x7FFFFFFF)}"
        )


def inspect_nfnt(font_path):
    with open(font_path, "rb") as file_handle:
        dos_header = file_handle.read(64)
        ne_offset = struct.unpack("<I", dos_header[60:64])[0]
        file_handle.seek(ne_offset)
        ne_header = file_handle.read(64)
        res_table_rel = struct.unpack("<H", ne_header[36:38])[0]
        res_table_abs = ne_offset + res_table_rel
        file_handle.seek(res_table_abs)
        align_shift = struct.unpack("<H", file_handle.read(2))[0]

        while True:
            type_id = struct.unpack("<H", file_handle.read(2))[0]
            if type_id == 0:
                break
            count = struct.unpack("<H", file_handle.read(2))[0]
            file_handle.read(4)
            clean_type = type_id & 0x7FFF
            for ii in range(count):
                off_u, len_u, flags, res_id_raw, unused = struct.unpack(
                    "<HHHH4s", file_handle.read(12)
                )
                if clean_type == 32513:
                    file_handle.seek(off_u << align_shift)
                    blob = file_handle.read(len_u << align_shift)
                    hdr = struct.unpack("<HHHHHHHH", blob[:16])
                    print(
                        f"\nNFNT res_id={res_id_raw & 0x7FFF} size={len(blob)} hdr={hdr}"
                    )
                    for off in range(0, 96, 16):
                        chunk = blob[off : off + 16]
                        print(
                            f"  {off:04x}: {' '.join(f'{byte:02x}' for byte in chunk)}"
                        )
                    return


def main():
    scan_dir = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_ISO_DIR
    rr_dir = os.path.join(scan_dir, "RR1CDWIN")
    inspect_nfnt(os.path.join(rr_dir, "FONT.DAT"))
    inspect_rr32(os.path.join(rr_dir, "RR32.EXE"))


if __name__ == "__main__":
    main()
