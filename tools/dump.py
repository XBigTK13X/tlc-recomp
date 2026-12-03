import json
import os
import re
import struct


EXE_PATH = "/mnt/mint/med/game/edu/The Learning Company/Reader Rabbit/RR 1/Reader Rabbit 1 Deluxe (1994)/RR1CDWIN/RR32.EXE"
DECOMP_C = os.path.join("work", "decomp", "rr32_decompiled.c")
OUT_PATH = os.path.join("work", "decomp", "data_tables.json")


def parse_pe_sections(exe_bytes):
    pe_offset = struct.unpack_from("<I", exe_bytes, 0x3C)[0]
    num_sections = struct.unpack_from("<H", exe_bytes, pe_offset + 6)[0]
    opt_header_size = struct.unpack_from("<H", exe_bytes, pe_offset + 20)[0]
    image_base = struct.unpack_from("<I", exe_bytes, pe_offset + 52)[0]
    section_table_offset = pe_offset + 24 + opt_header_size

    sections = []
    for ii in range(num_sections):
        entry_offset = section_table_offset + (ii * 40)
        raw_name = (
            exe_bytes[entry_offset : entry_offset + 8]
            .rstrip(b"\x00")
            .decode("ascii", errors="replace")
        )
        virt_size, virt_addr, raw_size, raw_ptr = struct.unpack_from(
            "<IIII", exe_bytes, entry_offset + 8
        )
        sections.append(
            {
                "name": raw_name,
                "va_start": image_base + virt_addr,
                "va_end": image_base + virt_addr + max(virt_size, raw_size),
                "raw_ptr": raw_ptr,
                "raw_size": raw_size,
            }
        )
    return image_base, sections


def read_va_bytes(exe_bytes, sections, target_va, length):
    for sec in sections:
        if sec["va_start"] <= target_va < sec["va_end"]:
            offset_in_sec = target_va - sec["va_start"]
            file_offset = sec["raw_ptr"] + offset_in_sec
            if file_offset + length <= len(exe_bytes):
                return exe_bytes[file_offset : file_offset + length]
    return None


def main():
    with open(EXE_PATH, "rb") as exe_handle:
        exe_bytes = exe_handle.read()

    with open(DECOMP_C, "r", encoding="utf-8") as decomp_handle:
        decomp_text = decomp_handle.read()

    image_base, sections = parse_pe_sections(exe_bytes)
    dat_refs = sorted(set(re.findall(r"\bDAT_([0-9a-fA-F]{8})\b", decomp_text)))

    resolved_globals = {}
    for hex_addr in dat_refs:
        va_addr = int(hex_addr, 16)
        chunk = read_va_bytes(exe_bytes, sections, va_addr, 64)
        if not chunk or len(chunk) < 16:
            continue

        u16_vals = list(struct.unpack_from("<16H", chunk, 0))
        i16_vals = list(struct.unpack_from("<16h", chunk, 0))
        u32_vals = list(struct.unpack_from("<8I", chunk, 0))

        ascii_preview = ""
        null_idx = chunk.find(b"\x00")
        if null_idx > 2 and all(32 <= byte_val < 127 for byte_val in chunk[:null_idx]):
            ascii_preview = chunk[:null_idx].decode("ascii")

        resolved_globals[f"DAT_{hex_addr.lower()}"] = {
            "va": f"0x{va_addr:08x}",
            "ascii": ascii_preview,
            "u16": u16_vals,
            "i16": i16_vals,
            "u32": u32_vals,
        }

    payload = {
        "image_base": f"0x{image_base:08x}",
        "sections": sections,
        "referenced_globals_count": len(resolved_globals),
        "globals": resolved_globals,
    }

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    with open(OUT_PATH, "w", encoding="utf-8") as out_handle:
        json.dump(payload, out_handle, indent=2)

    print(f"Extracted {len(resolved_globals)} referenced global symbols to {OUT_PATH}")


if __name__ == "__main__":
    main()
