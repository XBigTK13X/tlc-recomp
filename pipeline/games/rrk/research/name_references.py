import re

CONVERSION_PATTERN = re.compile(r"%(0?)(\d*)(?:\.(\d+))?([dsc])")
COMMON_LIBRARY = "Common"


def template_pattern(template):
    pieces = []
    position = 0
    for match in CONVERSION_PATTERN.finditer(template):
        pieces.append(re.escape(template[position : match.start()]))
        width = int(match.group(3) or match.group(2) or 0)
        conversion = match.group(4)
        if conversion == "d":
            pieces.append(r"\d{%d,}" % max(width, 1))
        elif conversion == "c":
            pieces.append("[A-Z0-9]")
        else:
            pieces.append("[A-Z0-9_]+")
        position = match.end()
    pieces.append(re.escape(template[position:]))
    return re.compile("".join(pieces), re.IGNORECASE)


def header_index(libraries):
    return {
        library_name: [(f"{prefix}_{name}", resource_id) for prefix, name, resource_id, _storage in parsed["names"]]
        for library_name, parsed in libraries.items()
    }


def expand(index, template, owner_libraries):
    pattern = template_pattern(template)
    by_lower = {name.lower(): name for name in index}
    owned = [by_lower[name.lower()] for name in owner_libraries]
    for scope in (owned, [COMMON_LIBRARY], sorted(index)):
        matches = []
        for library_name in scope:
            for full_name, resource_id in index[library_name]:
                if pattern.fullmatch(full_name):
                    matches.append((library_name, resource_id, full_name))
        if scope is owned:
            matches += [
                (COMMON_LIBRARY, resource_id, full_name)
                for full_name, resource_id in index[COMMON_LIBRARY]
                if pattern.fullmatch(full_name) and full_name not in {match[2] for match in matches}
            ]
        if matches:
            return matches, scope is not owned and scope != [COMMON_LIBRARY]
    return [], False


def write(path, source, scanner, libraries, owners):
    index = header_index(libraries)
    references = {}
    by_function = []
    unresolved = []
    for function in source.functions:
        if function.address not in scanner.start_set:
            continue
        templates = sorted(set(scanner.scan(function.address).names))
        if not templates:
            continue
        units = owners.get(function.address, [])
        unit_names = ", ".join(unit.name for unit in units) or "no activity"
        by_function.append(f"- {function.label()} ({unit_names}): {', '.join(f'`{name}`' for name in templates)}")
        for template in templates:
            matches, outside = expand(index, template, sorted({unit.library for unit in units}))
            if not matches:
                unresolved.append(f"- `{template}` in {function.label()} ({unit_names})")
            for library_name, resource_id, full_name in matches:
                line = f"- {function.label()} ({unit_names})"
                if "%" in template:
                    line += f" via `{template}`"
                if outside:
                    line += " [outside its activity library]"
                references.setdefault((library_name, resource_id, full_name), []).append(line)
    lines = ["# RRK Resource References", ""]
    for (library_name, resource_id, full_name), entries in sorted(references.items()):
        lines.extend([f"## {library_name}:{resource_id} {full_name}", ""])
        lines.extend(entries)
        lines.append("")
    lines.extend(["## Unresolved Names", ""] + unresolved)
    lines.extend(["", "## Names By Function", ""] + by_function)
    lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return {"resources": len(references), "functions": len(by_function), "unresolved": len(unresolved)}
