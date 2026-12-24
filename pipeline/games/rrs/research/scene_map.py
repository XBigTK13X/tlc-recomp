from pipeline.games.rrs.research import resource_references, screen_files
from pipeline.tlc import progress
from pipeline.tlc.research import machine_values as values

SHELL_NAME = "Shell"
PROLOGUES = ("push", "enter", "mov")


class Unit:
    def __init__(self, name, root, seeds, variants):
        self.name = name
        self.root = root
        self.seeds = seeds
        self.variants = variants
        self.depths = {}
        self.links = []


def unit_seeds(layout):
    seeds = {SHELL_NAME: (layout.STARTUP_VA,)}
    seeds.update(layout.SCREEN_CLASSES)
    seeds.update({name: (address,) for name, address in layout.OVERLAY_FUNCTIONS.items()})
    return seeds


def next_functions(scanner, link_map, address):
    called = {call.target for call in scanner.scans[address].calls} & scanner.start_set
    return called | set(link_map.handlers(address)) | set(link_map.methods(address))


def walk(unit, scanner, link_map, blocked):
    unit.depths = {address: 0 for address in unit.seeds}
    frontier = list(unit.seeds)
    while frontier:
        address = frontier.pop(0)
        unit.links.extend(link_map.links.get(address, []))
        for target in sorted(next_functions(scanner, link_map, address)):
            if link_map.is_game(target) and target not in blocked and target not in unit.depths:
                unit.depths[target] = unit.depths[address] + 1
                frontier.append(target)


def build_units(scanner, link_map):
    seeds = unit_seeds(scanner.layout)
    roots = {address for addresses in seeds.values() for address in addresses}
    units = []
    for name, addresses in seeds.items():
        unit = Unit(name, addresses[0], addresses, screen_files.variants_for(scanner.image, name))
        walk(unit, scanner, link_map, roots)
        units.append(unit)
    return units


def owners_by_function(units):
    owners = {}
    for unit in units:
        for address in unit.depths:
            owners.setdefault(address, []).append(unit.name)
    return owners


def states_of(layout, name):
    return [state for state, class_name in layout.STATE_CLASSES.items() if class_name == name]


def destinations(scanner, unit, owners):
    layout = scanner.layout
    states = set()
    in_order = False
    for address in unit.depths:
        if len(owners[address]) > 1:
            continue
        for call in scanner.scans[address].calls:
            if call.target == layout.STATE_GO_VA:
                states.update(values.constant_of(frozenset((atom,))) for atom in call.argument(0))
            in_order = in_order or call.target == layout.STATE_GO_NEXT_VA
    return sorted(states - {None}), in_order


def fragments(scanner, link_map):
    reached = {method for record in link_map.vtables.values() for method in record["methods"]}
    for address in scanner.starts:
        if address in link_map.references:
            reached |= next_functions(scanner, link_map, address)
        reached |= {call.target for call in scanner.scans[address].calls} | set(scanner.scans[address].immediates)
    found = []
    for address in scanner.starts:
        if not link_map.is_game(address):
            continue
        reasons = []
        if address not in reached:
            reasons.append("no caller")
        if scanner.first_instructions.get(address) not in PROLOGUES:
            reasons.append("no function start")
        if reasons:
            found.append((address, ", ".join(reasons)))
    return found


def _destination_text(layout, found):
    states, in_order = found
    texts = [f"`{layout.STATE_CLASSES[state]}` (state {state})" for state in states if state in layout.STATE_CLASSES]
    if in_order:
        texts.append("the next entry of the order table")
    return ", ".join(texts) or "none"


def _file_text(unit):
    return "; ".join(f"{variant.label}: {', '.join(variant.files)}".removeprefix(": ") for variant in unit.variants)


def _unit_lines(source, scanner, unit, owners, references):
    layout = scanner.layout
    lines = [f"## Scene {unit.name} {source.label_at(unit.root)}", ""]
    states = states_of(layout, unit.name)
    lines.append(f"States: {', '.join(str(state) for state in states) or 'none'}")
    lines.append(f"Goes to: {_destination_text(layout, destinations(scanner, unit, owners))}")
    lines.append(f"Files, in lookup order: {_file_text(unit)}")
    lines.append(f"Functions: {len(unit.depths)}")
    lines.append("")
    for title, certain in (("", True), (" leads", False)):
        for type_name, keys in references.unit_keys(unit, certain).items():
            lines.append(f"{type_name}{title}: {resource_references.grouped_text(keys)}")
    lines.append(f"Movies: {', '.join(references.unit_movies(unit)) or 'none'}")
    own = [link for link in unit.links if len(owners[link.owner]) == 1]
    lines.extend(["", "Handlers installed by this scene's own functions:", ""])
    lines.extend(f"- {link.role}: {source.label_at(link.handler)} from {source.label_at(link.owner)}" for link in own)
    lines.extend(["", "| Function | Depth | Shared |", "| :--- | ---: | ---: |"])
    for address in sorted(unit.depths, key=lambda key: (unit.depths[key], key)):
        lines.append(f"| {source.label_at(address)} | {unit.depths[address]} | {len(owners[address])} |")
    lines.append("")
    return lines


def _key_lines(items):
    types = {}
    for type_name, key in items:
        types.setdefault(type_name, []).append(key)
    return [f"- {type_name}: {resource_references.grouped_text(keys)}" for type_name, keys in sorted(types.items())]


def _file_lines(references):
    lines = ["## Files", "", "| File | Type | Count | Reached | Leads | Not reached |", "| :--- | :--- | ---: | ---: | ---: | ---: |"]
    for (file_name, type_name), counts in references.file_rows():
        lines.append(f"| {file_name} | {type_name} | {' | '.join(str(count) for count in counts)} |")
    lines.extend(["", "## Not Reached", "", "Resources with no load or play site found.", ""])
    lines.extend(_key_lines(references.unreached - references.shadowed))
    lines.extend(["", "Not reached here, but the same type and id is reached in another file:", ""])
    lines.extend(_key_lines(references.shadowed))
    lines.extend(["", f"Movies not reached: {', '.join(references.unreached_movies()) or 'none'}", ""])
    return lines


def write(path, source, scanner, link_map, units, references):
    layout = scanner.layout
    owners = owners_by_function(units)
    lines = [
        f"# {layout.GAME_TITLE} Scene Map",
        "",
        f"Draft generated by `{layout.RESEARCH_MODULE}`. A scene is one screen class (a state), an overlay, or the shell. It holds",
        f"the class's constructor, destructor, and message method, every handler installed on the way, and the game code",
        f"they reach ({layout.GAME_CODE_START_VA:08x} up to {layout.ENGINE_CODE_START_VA:08x}). `Shared` is the number of scenes that contain the function. Leads are",
        "guesses; `resource_references.md` says why for each one.",
        "",
    ]
    for position, unit in enumerate(units, start=1):
        progress.report("scenes", position, len(units))
        lines.extend(_unit_lines(source, scanner, unit, owners, references))
    lines.extend(_file_lines(references))
    pieces = fragments(scanner, link_map)
    lines.extend(["## Fragments", "", "Pieces of game code that are probably not real functions, or that nothing calls.", ""])
    lines.extend(f"- {source.label_at(address)}: {reason}" for address, reason in pieces)
    outside = [address for address in scanner.starts if link_map.is_game(address) and address not in owners]
    lines.extend(["", "## Functions In No Scene", ""])
    lines.extend(f"- {source.label_at(address)}" for address in outside)
    lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"fragments": len(pieces), "outside": len(outside)}
