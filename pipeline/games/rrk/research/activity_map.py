from collections import deque

from pipeline.tlc import progress


class ActivityUnit:
    def __init__(self, name, library, vtable, constructor):
        self.name = name
        self.library = library
        self.vtable = vtable
        self.constructor = constructor
        self.slots = []
        self.depths = {}
        self.fragment_depths = {}
        self.destinations = {}


def unit_name(layout, library, vtable):
    return layout.SECOND_CLASS_NAMES.get(vtable, library)


def read_slots(image, scanner, vtable, vtable_starts):
    slots = []
    for index in range(max(scanner.layout.ACTIVITY_SLOT_COUNTS)):
        address = vtable + index * 4
        if index and address in vtable_starts:
            break
        value = image.read_u32(address)
        if value not in scanner.start_set:
            break
        slots.append(value)
    short, long = scanner.layout.ACTIVITY_SLOT_COUNTS
    if len(slots) < short:
        raise ValueError(f"vtable {vtable:08x} has only {len(slots)} slots")
    return slots[: long if len(slots) >= long else short]


def library_opened(image, scanner, slots):
    address = slots[scanner.layout.ACTIVITY_SLOTS["open_library"] // 4]
    code = image.read_bytes(address, 0x80)
    for offset in range(len(code) - 4):
        value = int.from_bytes(code[offset : offset + 4], "little")
        if image.section_of(value) not in (None, ".text"):
            text = image.read_c_string(value, 32).decode("latin-1")
            if text.lower().endswith(".trl"):
                return text[:-4]
    return None


def slot_owners(units):
    owners = {}
    for unit in units:
        for address in set(unit.slots):
            owners.setdefault(address, set()).add(unit.vtable)
    return owners


def walk(unit, image, scanner, foreign, constructors):
    slot_count = scanner.layout.ACTIVITY_SLOT_COUNTS
    queue = deque()
    queue.append((unit.constructor, 0))
    for address in unit.slots:
        if scanner.is_game_address(address) and address not in foreign:
            queue.append((address, 0))
    while queue:
        address, depth = queue.popleft()
        if address in unit.depths:
            continue
        unit.depths[address] = depth
        scan = scanner.scan(address)
        children = [(target, depth + 1) for target in scan.calls]
        children += [(target, 1) for target in scan.pointers]
        for vtable in scan.vtables:
            if vtable != unit.vtable:
                children += [(target, depth + 1) for target in _helper_slots(image, scanner, vtable, max(slot_count))]
        for target, child_depth in sorted(children, key=lambda child: child[1]):
            if target in constructors and target != unit.constructor:
                unit.destinations.setdefault(constructors[target], set()).add(address)
            elif target in scanner.start_set and scanner.is_game_address(target) and target not in foreign:
                queue.append((target, child_depth))


def _helper_slots(image, scanner, vtable, limit):
    targets = []
    for index in range(limit):
        value = image.read_u32(vtable + index * 4)
        if value not in scanner.start_set:
            break
        targets.append(value)
    return targets


def build_units(image, scanner):
    layout = scanner.layout
    units = [
        ActivityUnit(unit_name(layout, library, vtable), library, vtable, constructor)
        for library, vtable, constructor in layout.ACTIVITY_CLASSES
    ]
    vtable_starts = {unit.vtable for unit in units}
    vtable_starts.update((layout.ACTIVITY_BASE_VTABLE_VA, layout.ACTIVITY_SPEECH_BASE_VTABLE_VA))
    for unit in units:
        unit.slots = read_slots(image, scanner, unit.vtable, vtable_starts)
        opened = library_opened(image, scanner, unit.slots)
        if opened is None or opened.lower() != unit.library.lower():
            raise ValueError(f"vtable {unit.vtable:08x} opens {opened}, expected {unit.library}")
    owners = slot_owners(units)
    constructors = {unit.constructor: unit.name for unit in units}
    total = len(units)
    for index, unit in enumerate(units, start=1):
        progress.report("activities", index, total)
        foreign = {address for address, holders in owners.items() if unit.vtable not in holders}
        walk(unit, image, scanner, foreign, constructors)
        for address, depth in unit.depths.items():
            for fragment in scanner.fragments.get(address, []):
                unit.fragment_depths[fragment] = depth
    return units


def owners_by_function(units):
    owners = {}
    for unit in units:
        for address in list(unit.depths) + list(unit.fragment_depths):
            owners.setdefault(address, []).append(unit)
    return owners


def unreached_libraries(units, library_names):
    reached = {unit.library.lower() for unit in units}
    return [name for name in library_names if name.lower() not in reached]


def _delegate_lines(source, scanner, unit):
    rows = set()
    for address in unit.depths:
        for delegate in scanner.scan(address).delegates:
            target = delegate["target"]
            label = source.name_at(target) if target is not None else "not recovered"
            rows.add((delegate["event"], label, source.name_at(address)))
    return [f"- {event}: `{label}` registered in `{caller}`" for event, label, caller in sorted(rows)]


def write(path, source, scanner, units, library_names):
    owners = owners_by_function(units)
    slot_names = {offset // 4: name for name, offset in scanner.layout.ACTIVITY_SLOTS.items()}
    lines = ["# RRK Activity Map", ""]
    for unit in units:
        lines.extend([f"## Scene {unit.name} (library `{unit.library}`, vtable {unit.vtable:08x})", ""])
        lines.append(f"Constructor `{source.name_at(unit.constructor)}`, {len(unit.slots)} slots, {len(unit.depths)} functions.")
        lines.extend(["", "Slots:"])
        for index, address in enumerate(unit.slots):
            if scanner.is_game_address(address):
                role = slot_names.get(index, "")
                lines.append(f"- {index * 4:#04x} {role}: `{source.name_at(address)}`".replace("  ", " "))
        lines.extend(["", "Delegates:"])
        lines.extend(_delegate_lines(source, scanner, unit) or ["- none"])
        lines.extend(["", "Destinations:"])
        for destination, callers in sorted(unit.destinations.items()):
            names = ", ".join(f"`{source.name_at(address)}`" for address in sorted(callers))
            lines.append(f"- `{destination}` from {names}")
        if not unit.destinations:
            lines.append("- none")
        lines.extend(["", "| Function | Depth | Units |", "| :--- | ---: | ---: |"])
        for address, depth in sorted({**unit.depths, **unit.fragment_depths}.items()):
            lines.append(f"| `{source.name_at(address)}` @ {address:08x} | {depth} | {len(owners[address])} |")
        lines.append("")
    lines.extend(["## Fragments", "", "Pseudo functions that are part of the function before them:", ""])
    lines.extend(
        f"- `{source.name_at(entry)}`: {', '.join(f'`{source.name_at(fragment)}`' for fragment in fragments)}"
        for entry, fragments in sorted(scanner.fragments.items())
    )
    lines.extend(["", "## Not Reached", ""])
    lines.extend(f"- `{name}`: no activity class opens it" for name in unreached_libraries(units, library_names))
    orphans = [
        function
        for function in source.functions
        if scanner.is_game_address(function.address) and function.address in scanner.start_set
        and function.address not in owners
    ]
    lines.extend(["", "## Functions In No Activity", ""])
    lines.extend(f"- {function.label()}" for function in orphans)
    lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"owners": owners, "orphans": orphans}
