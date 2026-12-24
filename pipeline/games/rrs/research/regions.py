from pipeline.games.rrs import compositions
from pipeline.tlc.research import machine_values as values

COMPUTED = "computed"
REGION_HEADER = ["| Composition | Region | Rectangle (left, top, right, bottom) |", "| :--- | ---: | :--- |"]
HOTSPOT_HEADER = ["| Hot spot | Rectangle (left, top, right, bottom) | Line |", "| :--- | :--- | ---: |"]


def _composition_keys(unit, references):
    keys = {key for certain in (True, False) for key in references.unit_keys(unit, certain).get("COMB", ())}
    return sorted(keys, key=lambda key: (key.split(":")[0], int(key.split(":")[1])))


def composition_rows(resources, keys):
    rows = []
    for key in keys:
        for row in compositions.parse(resources["COMB"][key])["rows"]:
            if row["kind"] == compositions.REGION:
                rows.append((key, str(row["number"]), tuple(row["rectangle"])))
            elif row["kind"] == compositions.SEQUENCE_REGION:
                rows.append((key, f"sequence {row['number']}", tuple(row["rectangle"])))
    return rows


def hotspot_calls(scanner):
    calls = []
    for target in scanner.layout.HOTSPOT_CREATE_VAS:
        calls.extend(scanner.calls_by_target.get(target, []))
    return calls


def _rectangle_text(call):
    numbers = [values.constant_of(value) for value in call.rectangle or []]
    if not numbers:
        return COMPUTED
    return ", ".join(COMPUTED if number is None else str(number) for number in numbers)


def _hotspot_lines(source, references, calls):
    return [
        f"| {source.label_at(call.owner)} | ({_rectangle_text(call)}) | {references.lines.get(call.address, '')} |"
        for call in calls
    ]


def write(path, source, scanner, units, references):
    calls = hotspot_calls(scanner)
    owned = {address for unit in units for address in unit.depths}
    lines = [
        f"# {scanner.layout.GAME_TITLE} Regions",
        "",
        "Every region is a rectangle in window pixels. Most are `COMB` rows; the scene's code gives them meaning by number.",
        "`sequence` rows give the rectangle of a sequence that the composition reader does not load itself.",
        "`computed` corners come from a variable. Pictures from `COMB` rows are clickable by pixel and are not listed here.",
        "",
    ]
    counted = set()
    for unit in units:
        rows = composition_rows(references.resources, _composition_keys(unit, references))
        counted.update(key for key, _number, _rectangle in rows)
        mine = [call for call in calls if call.owner in unit.depths]
        if not rows and not mine:
            continue
        lines.extend([f"## Regions of scene {unit.name}", ""])
        if mine:
            lines.extend(HOTSPOT_HEADER + _hotspot_lines(source, references, mine) + [""])
        if rows:
            lines.extend(REGION_HEADER)
            lines.extend(f"| {key} | {number} | {rectangle} |" for key, number, rectangle in rows)
            lines.append("")
    outside = [call for call in calls if call.owner not in owned]
    if outside:
        lines.extend(["## Hot spots outside any scene", ""] + HOTSPOT_HEADER + _hotspot_lines(source, references, outside) + [""])
    every_row = composition_rows(references.resources, references.resources["COMB"])
    missing = sorted({key for key, _number, _rectangle in every_row} - counted)
    lines.extend([f"Compositions with regions but no scene: {', '.join(missing) or 'none'}", ""])
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"composition_regions": len(every_row), "without_scene": len(missing), "hotspots": len(calls), "outside": len(outside)}
