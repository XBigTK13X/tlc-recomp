import re
import struct

from pipeline.tlc.research import decomp_source, hotspot_tables, resource_index
from pipeline.tlc import progress

ROUTINE_NAMES = ("enter", "exit", "tick")
GLOBAL_ASSIGNMENT = r"\b{name} = (&?[A-Za-z_]*[0-9a-fA-F]{{8}});"


class ScreenTable:
    def __init__(self, address, routines):
        self.address = address
        self.routines = routines
        self.origins = []
        self.confirmed = False

    def routine_addresses(self):
        return [address for address in self.routines if address != 0]


def read_table(image, layout, address):
    try:
        values = struct.unpack("<3I", image.read_bytes(address, 4 * layout.STATE_TABLE_ENTRY_COUNT))
    except ValueError:
        return None
    code = image.section("CODE")
    code_end = code["start_va"] + code["virtual_size"]
    for value in values:
        if value != 0 and not code["start_va"] <= value < code_end:
            return None
    if values[0] == 0 and values[2] == 0:
        return None
    return list(values)


def find_tables(source, image, layout):
    tables = {}
    for switch_address, kind in layout.STATE_SWITCH_VAS.items():
        switch_name = source.name_at(switch_address)
        for function in source.functions:
            for call in decomp_source.find_calls(function, switch_name):
                if len(call["arguments"]) != 1:
                    continue
                argument = call["arguments"][0]
                for address, how in _resolve_argument(source, argument):
                    routines = read_table(image, layout, address)
                    if routines is None:
                        continue
                    table = tables.setdefault(address, ScreenTable(address, routines))
                    table.confirmed = True
                    table.origins.append(f"{kind} from {function.label()} line {call['line']}{how}")
    _add_candidates(source, image, layout, tables)
    return tables


def _resolve_argument(source, argument):
    value = decomp_source.unwrap_argument(argument)
    if value.startswith("&"):
        address = decomp_source.global_address(value)
        return [] if address is None else [(address, "")]
    if not re.fullmatch(r"_?DAT_[0-9a-fA-F]{8}", value):
        return []
    pattern = re.compile(GLOBAL_ASSIGNMENT.format(name=re.escape(value)))
    resolved = []
    for function in source.functions:
        for line_number, text in function.code_lines():
            match = pattern.search(text)
            if match:
                address = decomp_source.global_address(match.group(1))
                if address is not None:
                    resolved.append((address, f" (via `{value}` set in {function.label()} line {line_number})"))
    return resolved


def _add_candidates(source, image, layout, tables):
    data = image.section("DATA")
    data_bytes = image.data[data["raw_pointer"] : data["raw_pointer"] + data["raw_size"]]
    starts = set(source.by_address)
    referenced = set()
    reference_pattern = re.compile(r"(?:PTR_(?:FUN_|LAB_|DAT_)?|DAT_)([0-9a-fA-F]{8})")
    for function in source.functions:
        for match in reference_pattern.finditer(function.text()):
            referenced.add(int(match.group(1), 16))
    table_size = 4 * layout.STATE_TABLE_ENTRY_COUNT
    matches = {}
    for offset in range(len(data_bytes) - table_size):
        enter, exit_routine, tick = struct.unpack_from("<3I", data_bytes, offset)
        if enter not in starts or tick not in starts or (exit_routine != 0 and exit_routine not in starts):
            continue
        matches[data["start_va"] + offset] = [enter, exit_routine, tick]
    confirmed_bytes = set()
    for address in tables:
        confirmed_bytes.update(range(address, address + table_size))
    for address, routines in matches.items():
        if address - 4 in matches or address + 4 in matches:
            continue
        if confirmed_bytes.intersection(range(address, address + table_size)):
            continue
        if routines[1] != 0 and address not in referenced:
            continue
        table = ScreenTable(address, routines)
        table.origins.append("data-section candidate (three routine pointers; not seen passed to a screen switch)")
        tables[address] = table


def helper_functions(source, layout, root):
    helpers = []
    seen = {root.name}
    frontier = [(root, 0)]
    while frontier:
        function, depth = frontier.pop(0)
        if depth >= layout.SCREEN_HELPER_DEPTH:
            continue
        for callee_name in function.calls:
            callee = source.by_name[callee_name]
            if callee_name in seen or len(callee.called_by) > layout.SCREEN_HELPER_CALLER_LIMIT:
                continue
            seen.add(callee_name)
            helpers.append(callee)
            frontier.append((callee, depth + 1))
    return helpers


def screen_label(source, layout, table, loaders, index):
    enter = source.function_at(table.routines[0])
    if enter is None:
        return "unnamed"
    backgrounds = []
    for function in [enter] + helper_functions(source, layout, enter):
        for load in resource_index.resource_loads(function, loaders):
            if load["type"] == "PMAP" and load["id"] not in backgrounds:
                backgrounds.append(load["id"])
    if not backgrounds:
        return "no background load in enter"
    return "background " + ", ".join(index.describe("PMAP", number) for number in backgrounds)


def write(path, source, image, layout, index, loaders, cutscene_targets):
    tables = find_tables(source, image, layout)
    ordered = sorted(tables.values(), key=lambda table: (not table.confirmed, table.address))
    cutscene_starts = _cutscene_starts_by_function(cutscene_targets)
    lines = [
        f"# {layout.GAME_TITLE} Screen State Tables",
        "",
        f"Research notes generated by `{layout.RESEARCH_MODULE}`. A screen state table is three routine",
        "pointers (enter, exit, tick). Confirmed tables are passed to a screen switch routine; candidates",
        "only look like tables in the data section and may be callback arrays.",
        "Helpers are callees up to depth 2 with at most 3 callers, so shared engine code is left out.",
        "",
    ]
    for position, table in enumerate(ordered, start=1):
        progress.report("screen tables", position, len(ordered))
        status = "confirmed" if table.confirmed else "candidate"
        lines.append(f"## Table @ {table.address:08x} ({status}, {screen_label(source, layout, table, loaders, index)})")
        lines.append("")
        for origin in sorted(set(table.origins)):
            lines.append(f"- {origin}")
        lines.append("")
        for routine_name, address in zip(ROUTINE_NAMES, table.routines):
            if address == 0:
                lines.append(f"### {routine_name}: none")
                lines.append("")
                continue
            lines.append(f"### {routine_name}: {source.label_at(address)}")
            lines.append("")
            function = source.function_at(address)
            if function is None:
                lines.append("Not decompiled.")
                lines.append("")
                continue
            lines.extend(_routine_details(source, layout, function, loaders, index, cutscene_starts))
            lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return tables


def _cutscene_starts_by_function(cutscene_targets):
    starts = {}
    for address, origins in cutscene_targets.items():
        for origin in origins:
            match = re.search(r"`(\w+)` @", origin)
            if match:
                starts.setdefault(match.group(1), set()).add(address)
    return starts


def _routine_details(source, layout, function, loaders, index, cutscene_starts):
    lines = []
    members = [(function, "")] + [(helper, f" via {helper.label()}") for helper in helper_functions(source, layout, function)]
    loads = []
    hotspots = []
    scripts = []
    for member, via in members:
        for load in resource_index.resource_loads(member, loaders):
            loads.append(f"- {load['type']} {index.describe(load['type'], load['id'])} (line {load['line']}{via})")
        for hotspot in hotspot_tables.hotspots_in(source, layout, member):
            hotspots.append(f"- {hotspot_tables.format_rectangle(source, layout, hotspot)} (line {hotspot['line']}{via})")
        for address in sorted(cutscene_starts.get(member.name, ())):
            scripts.append(f"- script @ {address:08x}{via}")
    lines.append("Resources loaded:" if loads else "Resources loaded: none with constant ids")
    lines.extend(loads)
    if hotspots:
        lines.append("")
        lines.append("Hotspots registered:")
        lines.extend(hotspots)
    if scripts:
        lines.append("")
        lines.append("Cutscene scripts started:")
        lines.extend(scripts)
    return lines
