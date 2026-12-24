from pipeline.tlc.research import labels, machine_values as values

COMPUTED = "computed"
HEADER = ["| Region | Rectangle (left, top, width, height) | Created in | Line |", "| :--- | :--- | :--- | ---: |"]


class Region:
    def __init__(self, call, owner, line, arguments):
        self.call = call
        self.owner = owner
        self.line = line
        self.arguments = arguments


def _number(scanner, value):
    constant = values.constant_of(value)
    if constant is not None:
        return constant
    if len(value) != 1:
        return None
    atom = next(iter(value))
    if atom[0] != values.GLOBAL or atom[1] in scanner.global_values or not scanner.is_initialized(atom[1]):
        return None
    return scanner.image.read_u32(atom[1]) + atom[2]


def _region_text(value):
    texts = []
    for atom in sorted(value, key=str):
        if atom[0] == values.RANGE and atom[3] is not None:
            last = atom[1] + atom[2] * (atom[3] - 1)
            texts.append(f"{atom[1]:#x}" if atom[3] == 1 else f"{atom[1]:#x}..{last:#x}")
        elif atom[0] == values.RANGE and atom[1] > 0:
            texts.append(f"{atom[1]:#x} + ?")
        else:
            texts.append(COMPUTED)
    return " or ".join(dict.fromkeys(texts))


def collect(scanner, lines):
    count = scanner.layout.HOTSPOT_ARGUMENT_COUNT
    regions = []
    for target in scanner.layout.HOTSPOT_CREATE_VAS:
        for call in scanner.calls_by_target.get(target, []):
            arguments = [call.argument(index) for index in range(count)]
            callers = scanner.calls_by_target.get(call.owner, [])
            if callers and any(values.has_argument(value) for value in arguments):
                for caller in callers:
                    passed = [values.substitute(value, caller.arguments) for value in arguments]
                    regions.append(Region(call, caller.owner, lines.get(caller.address), passed))
            else:
                regions.append(Region(call, call.owner, lines.get(call.address), arguments))
    return regions


def _row(source, scanner, region):
    numbers = [_number(scanner, value) for value in region.arguments[1:]]
    rectangle = ", ".join(COMPUTED if number is None else str(number) for number in numbers)
    created = source.label_at(region.owner)
    if region.owner != region.call.owner:
        created += f" through `{source.name_at(region.call.owner)}`"
    line = "" if region.line is None else region.line
    return f"| {_region_text(region.arguments[0])} | ({rectangle}) | {created} | {line} |"


def write(path, source, scanner, units, owners, lines):
    regions = collect(scanner, lines)
    output = [
        f"# {scanner.layout.GAME_TITLE} Regions",
        "",
        "Every region creation, in creation order per function. The last region created wins an overlap.",
        "`computed` values come from a picture's size or a variable.",
        "",
    ]
    for unit in units:
        rows = [_row(source, scanner, region) for region in regions if region.owner in unit.depths]
        if rows:
            output.extend([f"## Regions of scene {unit.name}", ""] + HEADER + rows + [""])
    outside = [_row(source, scanner, region) for region in regions if region.owner not in owners]
    if outside:
        output.extend(["## Regions outside any unit", ""] + HEADER + outside + [""])
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(output))
    fixed = [region for region in regions if all(_number(scanner, value) is not None for value in region.arguments[1:])]
    return {"regions": len(regions), "fixed": len(fixed), "outside": len(outside)}
