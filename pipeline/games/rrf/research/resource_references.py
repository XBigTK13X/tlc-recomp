from pipeline.games.rrf import fingerprint
from pipeline.games.rrf.research import reference_sites
from pipeline.tlc import progress
from pipeline.tlc.research import labels, machine_sites

BLOCK_SIZE = 100
CONTAINER_ORDER = ("HD", "CD")
EXACT_TITLE = "Ids"
INFERRED_TITLE = "Ids inferred"
UNKNOWN_KIND = "track or untagged"
KNOWN_KINDS = ("ANG", "CHR", "KWAV", "SNCM", "SNC", "FNT0", "P800")


class References:
    def __init__(self, source, scanner, entries, owners):
        self.source = source
        self.scanner = scanner
        self.entries = entries
        self.owners = owners
        self.used = reference_sites.used_ids(entries)
        self.sites = reference_sites.resource_sites(scanner, self.used)
        self.runs = machine_sites.infer_runs(self.sites, self.used)
        self.movies = reference_sites.movie_sites(scanner)
        self.lines = machine_sites.line_numbers(source, scanner)
        self.exact_sites = {}
        self.inferred_sites = {}
        for site in self.sites:
            for number in site.exact:
                self.exact_sites.setdefault(number, []).append(site)
            for base in site.bases:
                for number in self.runs[base]:
                    self.inferred_sites.setdefault(number, []).append((site, base))
        self.exact_ids = self.exact_sites.keys() & self.used
        self.inferred_ids = (self.inferred_sites.keys() & self.used) - self.exact_ids
        self.unreached_ids = self.used - self.exact_ids - self.inferred_ids
        self.absent_ids = self.exact_sites.keys() - self.used - {0}

    def unit_ids(self, unit):
        exact = {number for site in self.sites if site.owner in unit.depths for number in site.exact} & self.used
        inferred = {
            number
            for site in self.sites
            if site.owner in unit.depths
            for base in site.bases
            for number in self.runs[base]
        }
        return {EXACT_TITLE: exact, INFERRED_TITLE: inferred - exact}

    def unit_movies(self, unit):
        return sorted(name for name, plays in self.movies.items() if any(owner in unit.depths for owner, _, _ in plays))

    def unreached_movies(self):
        return [name for name in fingerprint.MOVIE_FILES if name not in self.movies]

    def _owner_names(self, numbers):
        names = set()
        for number in numbers:
            for site in self.exact_sites.get(number, []):
                names.update(self.owners.get(site.owner, ["engine"]))
            for site, _base in self.inferred_sites.get(number, []):
                names.update(self.owners.get(site.owner, ["engine"]))
        return sorted(names)

    def block_lines(self):
        blocks = {}
        for number in self.used:
            blocks.setdefault(number // BLOCK_SIZE, set()).add(number)
        lines = ["## Id Blocks", "", "| Ids | Containers | Used | Exact | Inferred | Not reached | Units |"]
        lines.append("| :--- | :--- | ---: | ---: | ---: | ---: | :--- |")
        for block, numbers in sorted(blocks.items()):
            containers = [name for name in CONTAINER_ORDER if numbers & self.entries[name].keys()]
            counts = [len(numbers & group) for group in (self.exact_ids, self.inferred_ids, self.unreached_ids)]
            units = ", ".join(self._owner_names(numbers)) or "none"
            lines.append(
                f"| {labels.run_text((min(numbers), max(numbers)))} | {'+'.join(containers)} | {len(numbers)} "
                f"| {counts[0]} | {counts[1]} | {counts[2]} | {units} |"
            )
        lines.append("")
        return lines

    def _base_below(self, number):
        below = [
            (base[0], site)
            for site in self.sites
            for base in site.bases
            if base[0] < number and self.used.issuperset(range(base[0], number))
        ]
        if not below:
            return "none"
        base, site = max(below, key=lambda pair: pair[0])
        return f"{base} + ? in {self.source.label_at(site.owner)} ({labels.owner_text(self.owners, site.owner)})"

    def unreached_lines(self):
        lines = ["## Not Reached", "", "Used ids with no load or play site found. A computed base below a run, with no gap between, is a lead only.", ""]
        for run in labels.runs(self.unreached_ids):
            kinds = sorted({self.kind_text(number) for number in range(run[0], run[1] + 1)})
            lines.append(f"- {labels.run_text(run)} ({', '.join(kinds)}): {self._base_below(run[0])}")
        lines.append("")
        lines.append("Movies not reached: " + (", ".join(self.unreached_movies()) or "none"))
        lines.append("")
        return lines

    def kind_text(self, number):
        parts = []
        for name in CONTAINER_ORDER:
            entry = self.entries[name].get(number)
            if entry is not None:
                kind = entry["kind"] if entry["kind"] in KNOWN_KINDS else UNKNOWN_KIND
                parts.append(f"{name} {kind}")
        return " over ".join(parts)

    def _site_line(self, site, note):
        role = self.scanner.layout.RESOURCE_REFERENCE_ROLES[site.target]
        line = self.lines.get(site.address)
        where = f" line {line}" if line is not None else ""
        passed = f" through `{self.source.name_at(site.passed_to)}`" if site.passed_to is not None else ""
        owner = labels.owner_text(self.owners, site.owner)
        return f"- {role} in {self.source.label_at(site.owner)}{where}{passed} ({owner}){note}"

    def _id_lines(self, number):
        lines = [f"## {number} {self.kind_text(number)}", ""]
        for site in self.exact_sites.get(number, []):
            lines.append(self._site_line(site, "" if len(site.exact) == 1 and not site.bases else f", one of {len(site.exact)}"))
        for site, base in self.inferred_sites.get(number, []):
            step = f" * {base[1]}" if base[1] > 1 else ""
            lines.append(self._site_line(site, f", inferred from {base[0]} + ?{step}"))
        lines.append("")
        return lines

    def _movie_lines(self):
        lines = []
        for name in sorted(self.movies):
            lines.extend([f"## {name}", ""])
            for owner, address, target in self.movies[name]:
                line = self.lines.get(address)
                where = f" line {line}" if line is not None else ""
                opener = self.scanner.layout.MOVIE_OPEN_VAS[target]
                lines.append(f"- movie in {self.source.label_at(owner)}{where} ({labels.owner_text(self.owners, owner)}), {opener}")
            lines.append("")
        return lines

    def _base_lines(self):
        lines = ["## Computed Bases", "", "Sites whose id is `base + ?`, with the used ids inferred for each base.", ""]
        for base, run in sorted(self.runs.items()):
            for site in (site for site in self.sites if base in site.bases):
                step = f" * {base[1]}" if base[1] > 1 else ""
                lines.append(self._site_line(site, f": {base[0]} + ?{step}, inferred {labels.spans(run)}"))
        unresolved = [site for site in self.sites if site.unresolved]
        lines.extend(["", "## Unresolved Sites", ""])
        lines.extend(self._site_line(site, "") for site in unresolved)
        lines.extend(["", "## Ids Without An Entry", ""])
        for number in sorted(self.absent_ids):
            lines.append(f"- {number}: " + ", ".join(self.source.label_at(site.owner) for site in self.exact_sites[number]))
        lines.append("")
        return lines

    def write(self, path):
        title = self.scanner.layout.GAME_TITLE
        lines = [
            f"# {title} Resource References",
            "",
            "Every load or play site per id, read from the machine code. `HD over CD` means both containers hold the id and",
            "HD wins. `one of N` is a counted choice or loop, an upper bound. `inferred` is a guess from `base + ?`.",
            "Line numbers refer to the decompiled file.",
            "",
        ]
        numbers = sorted(self.exact_ids | self.inferred_ids)
        for position, number in enumerate(numbers, start=1):
            progress.report("references", position, len(numbers))
            lines.extend(self._id_lines(number))
        lines.extend(self._movie_lines())
        lines.extend(self._base_lines())
        with open(path, "w", encoding="utf-8") as file_handle:
            file_handle.write("\n".join(lines))
        return {
            "sites": len(self.sites),
            "used": len(self.used),
            "exact": len(self.exact_ids),
            "inferred": len(self.inferred_ids),
            "not_reached": len(self.unreached_ids),
            "unresolved_sites": sum(1 for site in self.sites if site.unresolved),
            "movies": len(self.movies),
        }
