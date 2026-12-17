def _object_label(key, names):
    if key is None:
        return "unknown object"
    if key == ("this",):
        return "the activity"
    if key[0] in ("member", "array"):
        label = f"{key[0]} {key[1]:#x}"
        if names.get(key[1]):
            label += " " + ", ".join(f"`{name}`" for name in sorted(names[key[1]]))
        return label
    return "unknown object"


def _rectangle(values):
    return "(" + ", ".join("computed" if value is None else str(value) for value in values) + ")"


def _delegate_text(source, event, target):
    label = source.name_at(target) if target is not None else "not recovered"
    return f"{event} `{label}`"


def collect(scanner, addresses):
    names = {}
    member_delegates = {}
    for address in addresses:
        scan = scanner.scan(address)
        for key, name in scan.bindings:
            if key and key[0] in ("member", "array"):
                names.setdefault(key[1], set()).add(name)
        for delegate in scan.delegates:
            key = delegate["object"]
            if key and key[0] == "member":
                member_delegates.setdefault(key[1], set()).add((delegate["event"], delegate["target"]))
    return names, member_delegates


def region_rows(source, scanner, addresses, member_delegates):
    rows = []
    for address in sorted(addresses):
        scan = scanner.scan(address)
        for number, region in enumerate(scan.regions):
            delegates = {
                (delegate["event"], delegate["target"])
                for delegate in scan.delegates
                if delegate["object"] == ("region", number)
            }
            if region["member"] is not None:
                delegates |= member_delegates.get(region["member"], set())
            text = ", ".join(sorted(_delegate_text(source, event, target) for event, target in delegates))
            member = "" if region["member"] is None else f"{region['member']:#x}"
            rows.append(
                f"| {_rectangle(region['rectangle'])} | `{source.name_at(address)}` @ {region['address']:08x} "
                f"| {member} | {text or 'none'} |"
            )
    return rows


def sprite_rows(source, scanner, addresses, names):
    region_members = {
        region["member"] for address in addresses for region in scanner.scan(address).regions
    }
    rows = set()
    for address in addresses:
        for delegate in scanner.scan(address).delegates:
            key = delegate["object"]
            if delegate["event"] not in scanner.layout.POINTER_EVENTS:
                continue
            if key and (key[0] == "region" or (key[0] == "member" and key[1] in region_members)):
                continue
            rows.add(
                f"- {_object_label(key, names)}: {_delegate_text(source, delegate['event'], delegate['target'])} "
                f"(registered in `{source.name_at(address)}`)"
            )
    return sorted(rows)


def write(path, source, scanner, units, owners):
    header = ["| Rectangle (l, t, r, b) | Created in | Member | Delegates |", "| :--- | :--- | :--- | :--- |"]
    lines = ["# RRK Regions And Clickable Sprites", ""]
    counts = {"regions": 0, "sprites": 0}
    seen = set()
    for unit in units:
        addresses = sorted(unit.depths)
        names, member_delegates = collect(scanner, addresses)
        rows = region_rows(source, scanner, addresses, member_delegates)
        sprites = sprite_rows(source, scanner, addresses, names)
        for address in addresses:
            seen.update(region["address"] for region in scanner.scan(address).regions)
        counts["sprites"] += len(sprites)
        if not rows and not sprites:
            continue
        lines.extend([f"## Regions of scene {unit.name}", ""])
        if rows:
            lines.extend(header + rows + [""])
        if sprites:
            lines.extend(["Clickable sprites:"] + sprites + [""])
    outside = [address for address in scanner.starts if address not in owners]
    rows = region_rows(source, scanner, outside, {})
    for address in outside:
        seen.update(region["address"] for region in scanner.scan(address).regions)
    if rows:
        lines.extend(["## Regions outside any activity", ""] + header + rows + [""])
    counts["regions"] = len(seen)
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return counts
