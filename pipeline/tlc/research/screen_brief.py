import argparse
import os
import re
import sys

from pipeline.tlc.research import decomp_source
from pipeline.tlc import progress

RESEARCH_FILES = {
    "screens": "screen_tables.md",
    "hotspots": "hotspot_tables.md",
    "cutscenes": "cutscene_scripts.md",
    "references": "resource_references.md",
}
MODULE_NAME = "pipeline.tlc.research.screen_brief"
TOPIC_DIRECTORY = "by_topic"
FUNCTION_PATTERN = re.compile(r"`([A-Za-z_][A-Za-z0-9_]*)` @ ([0-9a-fA-F]{8})")
TABLE_HEADING_PATTERN = re.compile(r"Table @ ([0-9a-fA-F]{8})")
HOTSPOT_TABLE_PATTERN = re.compile(r"table ([0-9a-fA-F]{8})")
BARE_FUNCTION_PATTERN = re.compile(r"`([A-Za-z_][A-Za-z0-9_]*)`")
LOAD_PATTERN = re.compile(r"^- loads \S+ \S+ in `([A-Za-z_][A-Za-z0-9_]*)` @ [0-9a-fA-F]{8} line (\d+)")
ROUTINE_PATTERN = re.compile(r"^### (enter|exit|tick): `([A-Za-z_][A-Za-z0-9_]*)`")


def split_sections(text, marker):
    sections = []
    current = None
    for line in text.split("\n"):
        if line.startswith(marker):
            current = [line]
            sections.append(current)
        elif current is not None:
            current.append(line)
    return ["\n".join(section).rstrip() for section in sections]


def pack_key_pattern(packs):
    ordered = sorted(packs, key=len, reverse=True)
    return re.compile(r"\b(" + "|".join(re.escape(pack) for pack in ordered) + r"):(-?\d+)")


def read_text(path):
    with open(path, "r", encoding="utf-8") as file_handle:
        return file_handle.read()


def select_screen_tables(text, key_pattern):
    selected = []
    for section in split_sections(text, "## "):
        if key_pattern.search(section):
            selected.append(section)
    return selected


def table_addresses(sections):
    addresses = set()
    for section in sections:
        match = TABLE_HEADING_PATTERN.search(section.split("\n", 1)[0])
        if match:
            addresses.add(match.group(1).lower())
    return addresses


def routine_roles(sections):
    roles = {}
    for section in sections:
        match = TABLE_HEADING_PATTERN.search(section.split("\n", 1)[0])
        if not match:
            continue
        for line in section.split("\n"):
            routine = ROUTINE_PATTERN.match(line)
            if routine:
                roles.setdefault(routine.group(2), []).append(f"{routine.group(1)} {match.group(1).lower()}")
    return roles


def select_hotspots(text, addresses):
    selected = []
    for section in split_sections(text, "## "):
        heading = section.split("\n", 1)[0]
        if any(address.lower() in addresses for address in HOTSPOT_TABLE_PATTERN.findall(heading)):
            selected.append(section)
    return selected


def select_cutscenes(text, key_pattern):
    return [section for section in split_sections(text, "## ") if key_pattern.search(section)]


def pack_line(section):
    for line in section.split("\n"):
        if line.startswith("In pack:"):
            return line
    return ""


def summarize_references(text, key_pattern):
    summaries = []
    function_ids = {}
    sections = [section for section in split_sections(text, "## ") if key_pattern.search(pack_line(section))]
    for position, section in enumerate(sections, start=1):
        progress.report("resource ids", position, len(sections))
        lines = section.split("\n")
        number = lines[0][3:].split(" ", 1)[0]
        loads = {}
        constants = []
        notes = []
        in_code = False
        for line in lines[1:]:
            if line.startswith("```"):
                in_code = not in_code
                continue
            if in_code or not line.strip():
                continue
            load = LOAD_PATTERN.match(line)
            if load:
                loads.setdefault(load.group(1), []).append(load.group(2))
            elif line.startswith("- uses"):
                notes.append(line[2:].replace("cutscene script @ ", "script ").strip())
            elif line.startswith("### "):
                constants.extend(match.group(1) for match in FUNCTION_PATTERN.finditer(line))
            elif "functions contain this number" in line:
                notes.append(f"constant in {line.split(' ', 1)[0]} functions (shared code)")
        constants = [name for name in dict.fromkeys(constants) if name not in loads]
        parts = [f"- `{number}` {pack_line(section)[len('In pack: '):]}"]
        if loads:
            parts.append("loads " + ", ".join(f"`{name}` {'/'.join(numbers)}" for name, numbers in loads.items()))
        if constants:
            parts.append("constant in " + ", ".join(f"`{name}`" for name in constants))
        parts.extend(notes)
        summaries.append("; ".join(parts))
        for name in list(loads) + constants:
            function_ids.setdefault(name, set()).add(number)
    return summaries, function_ids


def topic_function_names(decomp_dir, topics):
    names = {}
    for topic in topics:
        path = os.path.join(decomp_dir, TOPIC_DIRECTORY, topic)
        with open(path, "r", encoding="utf-8", errors="replace") as file_handle:
            for line in file_handle:
                match = decomp_source.HEADER_PATTERN.match(line.rstrip("\n"))
                if match:
                    names.setdefault(match.group(1), topic)
    return names


def function_span(function):
    numbered = [line_number for line_number, text in function.lines if text.strip()]
    if not numbered:
        return None
    return numbered[0], numbered[-1]


def mentioned_functions(sections):
    names = []
    for section in sections:
        names.extend(BARE_FUNCTION_PATTERN.findall(section))
    return names


def screen_window(functions_by_name, anchors):
    addresses = [functions_by_name[name].address for name in anchors if name in functions_by_name]
    if not addresses:
        return None
    return min(addresses), max(addresses)


def function_index(functions_by_name, wanted, topics_by_name, function_ids, roles):
    window = screen_window(functions_by_name, list(function_ids) + list(roles))
    rows = []
    for name in wanted:
        function = functions_by_name.get(name)
        if function is None:
            continue
        anchored = name in function_ids or name in roles
        if not anchored and (window is None or not window[0] <= function.address <= window[1]):
            continue
        span = function_span(function)
        if span is None:
            continue
        ids = sorted(function_ids.get(name, set()), key=lambda value: int(value))
        rows.append((function.address, name, span, topics_by_name.get(name, ""), ids, roles.get(name, [])))
    rows.sort()
    lines = [
        "| Function | Address | Lines | Length | Topic | Pack ids | Role |",
        "| :--- | :--- | :--- | ---: | :--- | :--- | :--- |",
    ]
    for address, name, span, topic, ids, role in rows:
        shown_ids = ", ".join(ids[:8]) + (f" (+{len(ids) - 8})" if len(ids) > 8 else "")
        lines.append(f"| `{name}` | {address:08x} | {span[0]}-{span[1]} | {span[1] - span[0] + 1} | {topic} | {shown_ids} | {', '.join(role)} |")
    return lines


def build(research_dir, decomp_dir, decomp_prefix, title, packs, topics):
    key_pattern = pack_key_pattern(packs)
    texts = {name: read_text(os.path.join(research_dir, file_name)) for name, file_name in RESEARCH_FILES.items()}
    screens = select_screen_tables(texts["screens"], key_pattern)
    addresses = table_addresses(screens)
    roles = routine_roles(screens)
    hotspots = select_hotspots(texts["hotspots"], addresses)
    cutscenes = select_cutscenes(texts["cutscenes"], key_pattern)
    references, function_ids = summarize_references(texts["references"], key_pattern)
    topics_by_name = topic_function_names(decomp_dir, topics)
    decompiled_path = decomp_source.decompiled_path(decomp_dir, decomp_prefix)
    functions = decomp_source.parse_functions(decompiled_path)
    functions_by_name = {function.name: function for function in functions}
    wanted = list(dict.fromkeys(list(topics_by_name) + list(function_ids) + mentioned_functions(screens + hotspots + cutscenes)))
    lines = [
        f"# {title} Research Brief",
        "",
        f"Generated by `{MODULE_NAME}` for packs {', '.join(f'`{pack}`' for pack in packs)}.",
        f"Line numbers refer to `{decompiled_path}`.",
        f"Read one function with `sed -n '<start>,<end>p' {decompiled_path}`.",
        "",
        f"## Screen Tables ({len(screens)})",
        "",
    ]
    for section in screens:
        lines.append("#" + section)
        lines.append("")
    lines.extend([f"## Hotspots ({len(hotspots)} groups)", ""])
    for section in hotspots:
        lines.append("#" + section)
        lines.append("")
    lines.extend([f"## Cutscene Scripts ({len(cutscenes)})", ""])
    for section in cutscenes:
        lines.append("#" + section)
        lines.append("")
    lines.extend([f"## Resource Uses ({len(references)} ids)", "", "Line numbers after a loader name are the load sites.", ""])
    lines.extend(references)
    lines.append("")
    lines.extend(["## Function Index", ""])
    lines.extend(function_index(functions_by_name, wanted, topics_by_name, function_ids, roles))
    lines.append("")
    return "\n".join(lines)


def parse_arguments(arguments):
    parser = argparse.ArgumentParser(prog=f"python -m {MODULE_NAME}")
    parser.add_argument("research_dir")
    parser.add_argument("decomp_dir")
    parser.add_argument("output_path")
    parser.add_argument("--decomp-prefix", required=True, help="decomp file prefix, for example rr32")
    parser.add_argument("--title", required=True)
    parser.add_argument("--packs", required=True, help="comma separated containers, for example SORT256,SORT")
    parser.add_argument("--topics", required=True, help="comma separated by_topic files, for example activity_sort.c")
    return parser.parse_args(arguments)


def main(arguments):
    options = parse_arguments(arguments)
    for directory in (options.research_dir, os.path.join(options.decomp_dir, TOPIC_DIRECTORY)):
        if not os.path.isdir(directory):
            print(f"{directory}: directory not found", file=sys.stderr)
            return 2
    packs = [pack.strip() for pack in options.packs.split(",") if pack.strip()]
    topics = [topic.strip() for topic in options.topics.split(",") if topic.strip()]
    text = build(options.research_dir, options.decomp_dir, options.decomp_prefix, options.title, packs, topics)
    output_directory = os.path.dirname(os.path.abspath(options.output_path))
    os.makedirs(output_directory, exist_ok=True)
    with open(options.output_path, "w", encoding="utf-8") as file_handle:
        file_handle.write(text)
    print(f"wrote {options.output_path} ({len(text)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
