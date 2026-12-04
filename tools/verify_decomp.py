import json
import os
import sys


def main():
    decomp_dir = os.path.join("work", "decomp")
    symbols_path = os.path.join(decomp_dir, "rr32_symbols.json")
    sections_path = os.path.join(decomp_dir, "rr32_sections.json")
    lifted_path = os.path.join(decomp_dir, "rr32_lifted.c")
    data_bin_path = os.path.join(decomp_dir, "rr32_data.bin")

    for req_path in (symbols_path, sections_path, lifted_path, data_bin_path):
        if not os.path.isfile(req_path):
            print("FAIL: missing artifact", req_path)
            return 1

    with open(symbols_path, "r", encoding="utf-8") as sym_file:
        symbols = json.load(sym_file)

    by_offset = {}
    for entry in symbols:
        by_offset[entry["offset"]] = entry

    required_addrs = [
        (0x0041f294, "Sign-In enter"),
        (0x0041ba87, "Station Hub"),
        (0x0041dec7, "Control Panel"),
        (0x00420d42, "Sorter main loop"),
    ]
    failures = []
    for addr, label in required_addrs:
        if addr not in by_offset:
            failures.append("Missing %s (0x%08x)" % (label, addr))

    sorter_funcs = [
        entry for entry in symbols
        if 0x00420000 <= entry["offset"] <= 0x00426000 and not entry["is_external"]
    ]
    if len(sorter_funcs) < 80:
        failures.append("Too few Sorter functions in 0x00420000..0x00426000: %d" % len(sorter_funcs))

    param_checks = [
        (0x00411af2, 1),
        (0x00410ddc, 1),
        (0x00410e31, 3),
        (0x00410f40, 2),
        (0x004144e5, 6),
    ]
    for addr, min_params in param_checks:
        entry = by_offset.get(addr)
        if entry is None:
            failures.append("Missing core function 0x%08x" % addr)
        elif entry["param_count"] < min_params:
            failures.append(
                "Function 0x%08x (%s) param_count=%d < %d"
                % (addr, entry["name"], entry["param_count"], min_params)
            )

    with open(lifted_path, "r", encoding="utf-8") as lifted_file:
        lifted_text = lifted_file.read()

    in_stack_count = lifted_text.count("in_stack_00000004")

    print("Total symbols:", len(symbols))
    print("Sorter functions (0x00420580..0x00423b00):", len(sorter_funcs))
    for addr, min_params in param_checks:
        entry = by_offset.get(addr)
        if entry is not None:
            print(
                "Core 0x%08x %s: %s (%d params)"
                % (addr, entry["name"], entry["calling_convention"], entry["param_count"])
            )
    print("in_stack_00000004 occurrences in rr32_lifted.c:", in_stack_count)

    if failures:
        for msg in failures:
            print("FAIL:", msg)
        return 1

    print("ALL DECOMP CHECKS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
