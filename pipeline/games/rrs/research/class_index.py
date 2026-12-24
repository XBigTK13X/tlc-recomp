import bisect
import json
import os


def load(decomp_dir, decomp_prefix):
    with open(os.path.join(decomp_dir, f"{decomp_prefix}_classes.json"), "r", encoding="utf-8") as file_handle:
        return json.load(file_handle)


def containing_function(starts, address):
    position = bisect.bisect_right(starts, address)
    return starts[position - 1] if position else None


def _slot_rows(source, record):
    rows = []
    for slot, method in enumerate(record["methods"]):
        rows.append(f"| {4 * slot:#x} | {source.label_at(method)} |")
    return rows


def write(path, source, layout, classes, owners):
    starts = sorted(function.address for function in source.functions)
    lines = [
        f"# {layout.GAME_TITLE} Class Index",
        "",
        "Every class with a vtable, from the Borland type records. `Set in` lists the functions that store the vtable: its",
        "constructors, destructors, and inlined copies of them.",
        "",
    ]
    for record in sorted(classes, key=lambda entry: (entry["class"], entry["address"])):
        lines.extend([f"## {record['class']} vtable {record['address']:08x}", ""])
        setters = sorted({containing_function(starts, address) for address in record["references"]} - {None})
        names = [f"{source.label_at(address)} ({', '.join(owners.get(address, ['engine or no scene']))})" for address in setters]
        lines.extend([f"Set in: {'; '.join(names) or 'none'}", "", "| Slot | Method |", "| ---: | :--- |"])
        lines.extend(_slot_rows(source, record))
        lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"classes": len(classes), "methods": sum(len(record["methods"]) for record in classes)}
