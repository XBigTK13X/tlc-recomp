import struct


def extract_rr32_gamedata(exe_path):
    with open(exe_path, "rb") as file_handle:
        data = file_handle.read()

    if len(data) < 64 or data[:2] != b"MZ":
        return None

    pe_offset = struct.unpack("<I", data[60:64])[0]
    if data[pe_offset : pe_offset + 4] != b"PE\x00\x00":
        return None

    num_sections = struct.unpack("<H", data[pe_offset + 6 : pe_offset + 8])[0]
    opt_hdr_size = struct.unpack("<H", data[pe_offset + 20 : pe_offset + 22])[0]
    sec_table_off = pe_offset + 24 + opt_hdr_size

    data_section = b""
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
        if sec_name == "DATA":
            data_section = data[raw_ptr : raw_ptr + raw_size]
            break

    strings = []
    cur_chars = bytearray()
    for byte_val in data_section:
        if 32 <= byte_val <= 126:
            cur_chars.append(byte_val)
        else:
            if len(cur_chars) >= 4:
                strings.append(cur_chars.decode("ascii"))
            cur_chars.clear()

    cvc_words = []
    slot_masks = []
    sorter_masks = []
    ui_strings = []

    for item in strings:
        if (
            len(item) >= 300
            and len(item) % 3 == 0
            and item.isalpha()
            and item.islower()
        ):
            cvc_words = [item[ii : ii + 3] for ii in range(0, len(item), 3)]
        elif len(item) == 26 and set(item) <= set("abcdefghijklmnopqrstuvwxyz_-"):
            slot_masks.append(item)
        elif len(item) == 26 and set(item) <= {"0", "1"}:
            sorter_masks.append(item)
        else:
            ui_strings.append(item)

    return {
        "cvc_word_count": len(cvc_words),
        "cvc_words": cvc_words,
        "slot_masks": slot_masks,
        "sorter_masks": sorter_masks,
        "ui_strings": ui_strings,
    }
