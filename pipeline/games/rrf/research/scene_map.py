from pipeline.tlc import progress
from pipeline.tlc.research import labels, machine_values as values

DIRECTOR_NAME = "director"
PROLOGUES = ("push", "enter")


class Unit:
    def __init__(self, name, root, depths):
        self.name = name
        self.root = root
        self.depths = depths


def state_name(state):
    return f"state_{state:02d}"


def call_graph(source, scanner):
    graph = {}
    for function in source.functions:
        named = {source.by_name[name].address for name in function.calls}
        graph[function.address] = sorted((named | set(scanner.callees(function.address))) - {function.address})
    return graph


def callers_of(graph):
    callers = {}
    for address, callees in graph.items():
        for callee in callees:
            callers.setdefault(callee, set()).add(address)
    return callers


def _walk(graph, root, follows):
    depths = {root: 0}
    frontier = [root]
    while frontier:
        current = frontier.pop(0)
        for callee in graph[current]:
            if callee not in depths and follows(callee):
                depths[callee] = depths[current] + 1
                frontier.append(callee)
    return depths


def overlay_helpers(layout, callers):
    overlays = set(layout.OVERLAY_FUNCTIONS.values())
    owned = set(overlays)
    while True:
        added = {
            callee
            for callee, sources in callers.items()
            if callee >= layout.ENGINE_CODE_START_VA and callee not in owned and sources <= owned
        }
        if not added:
            return owned - overlays
        owned |= added


def build_units(source, scanner):
    layout = scanner.layout
    graph = call_graph(source, scanner)
    helpers = overlay_helpers(layout, callers_of(graph))
    roots = set(layout.STATE_FUNCTIONS.values()) | set(layout.OVERLAY_FUNCTIONS.values())

    def follows_game(callee):
        return callee < layout.ENGINE_CODE_START_VA and callee not in roots

    def follows_overlay(callee):
        return callee in helpers or follows_game(callee)

    units = [Unit(DIRECTOR_NAME, layout.DIRECTOR_VA, _walk(graph, layout.DIRECTOR_VA, follows_game))]
    for state, address in layout.STATE_FUNCTIONS.items():
        units.append(Unit(state_name(state), address, _walk(graph, address, follows_game)))
    for name, address in layout.OVERLAY_FUNCTIONS.items():
        units.append(Unit(name, address, _walk(graph, address, follows_overlay)))
    return units


def owners_by_function(units):
    owners = {}
    for unit in units:
        for address in unit.depths:
            owners.setdefault(address, []).append(unit.name)
    return owners


def destinations(scanner):
    layout = scanner.layout
    found = {}
    for state, address in layout.STATE_FUNCTIONS.items():
        numbers = {values.constant_of(frozenset((atom,))) for atom in scanner.scans[address].returned}
        found[state] = sorted(number for number in numbers if number is not None and 0 < number <= layout.STATE_QUIT and number != state)
    return found


def fragments(source, scanner):
    graph = call_graph(source, scanner)
    callers = callers_of(graph)
    found = []
    for address in scanner.starts:
        if address >= scanner.layout.ENGINE_CODE_START_VA:
            continue
        reasons = []
        if not callers.get(address):
            reasons.append("no caller")
        if scanner.first_instructions.get(address) not in PROLOGUES:
            reasons.append("no function start")
        if reasons:
            found.append((address, ", ".join(reasons)))
    return found


def _destination_text(layout, states):
    return ", ".join("quit" if state == layout.STATE_QUIT else f"`{state_name(state)}`" for state in states) or "none"


def _overlay_text(source, scanner, unit):
    called = {callee for address in unit.depths for callee in scanner.callees(address)}
    names = [name for name, address in scanner.layout.OVERLAY_FUNCTIONS.items() if address in called and address != unit.root]
    return ", ".join(f"`{name}`" for name in names) or "none"


def _cursor_text(scanner, unit):
    found = set()
    for address in unit.depths:
        for call in scanner.scans[address].calls:
            if call.target == scanner.layout.CURSOR_SELECT_VA:
                found.update(values.constant_of(frozenset((atom,))) for atom in call.argument(0))
    return ", ".join(str(number) for number in sorted(found - {None})) or "none"


def _unit_lines(source, scanner, unit, owners, references):
    lines = [f"## Scene {unit.name} {source.label_at(unit.root)}", ""]
    layout = scanner.layout
    states = {address: state for state, address in layout.STATE_FUNCTIONS.items()}
    if unit.root in states:
        state = states[unit.root]
        goes_to = destinations(scanner)
        arrivals = [other for other, targets in goes_to.items() if state in targets]
        lines.append(f"Id base: {layout.STATE_ID_BASES.get(state, 'none')}")
        lines.append(f"Goes to: {_destination_text(layout, goes_to[state])}")
        lines.append(f"Reached from: {_destination_text(layout, arrivals)}")
    lines.append(f"Overlays opened: {_overlay_text(source, scanner, unit)}")
    lines.append(f"Cursors: {_cursor_text(scanner, unit)}")
    lines.append(f"Functions: {len(unit.depths)}")
    lines.append("")
    for title, numbers in references.unit_ids(unit).items():
        lines.append(f"{title}: {labels.spans(numbers)}")
    movies = references.unit_movies(unit)
    lines.append("Movies: " + (", ".join(movies) or "none"))
    lines.extend(["", "| Function | Depth | Shared |", "| :--- | ---: | ---: |"])
    for address in sorted(unit.depths, key=lambda key: (unit.depths[key], key)):
        lines.append(f"| {source.label_at(address)} | {unit.depths[address]} | {len(owners[address])} |")
    lines.append("")
    return lines


def write(path, source, scanner, units, owners, references):
    layout = scanner.layout
    lines = [
        f"# {layout.GAME_TITLE} Scene Map",
        "",
        f"Draft generated by `{layout.RESEARCH_MODULE}`. A scene unit is a state or overlay function plus the game code",
        f"it reaches by calls and function pointers (below {layout.ENGINE_CODE_START_VA:08x}). An overlay also owns the engine",
        "helpers that only overlays call. `Shared` is the number of units that contain the function. Ids marked inferred come from",
        "`base + ?`: the run of used ids from that base up to the next known id, not a proven list.",
        "",
    ]
    for position, unit in enumerate(units, start=1):
        progress.report("scene units", position, len(units))
        lines.extend(_unit_lines(source, scanner, unit, owners, references))
    lines.extend(references.block_lines())
    lines.extend(references.unreached_lines())
    pieces = fragments(source, scanner)
    lines.extend(["## Fragments", "", "Pieces of game code that are probably not real functions, or that nothing calls.", ""])
    lines.extend(f"- {source.label_at(address)}: {reason}" for address, reason in pieces)
    outside = [address for address in scanner.starts if address < layout.ENGINE_CODE_START_VA and address not in owners]
    lines.extend(["", "## Functions In No Unit", ""])
    lines.extend(f"- {source.label_at(address)}" for address in outside)
    lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"fragments": len(pieces), "outside": len(outside)}
