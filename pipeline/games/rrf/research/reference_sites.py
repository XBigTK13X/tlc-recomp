import bisect

from pipeline.games.rrf import fingerprint
from pipeline.games.rrf.research import values
from pipeline.tlc.research import decomp_source

RESOLVE_DEPTH_LIMIT = 4
TABLE_ROW_LIMIT = 64
RUN_LIMIT = 1000
LOWEST_TABLE_ID = 100
MOVIE_PREFIX = "movies:"
MOVIE_NUMBER_PATTERN = "%02d"
MOVIE_HOURS = range(1, 13)


class Site:
    def __init__(self, call, target, value, passed_to):
        self.owner = call.owner
        self.address = call.address
        self.target = target
        self.value = value
        self.passed_to = passed_to
        self.exact = set()
        self.bases = set()
        self.unresolved = False


def call_sites(scanner, target, index, excluded=(), passed_to=None, visited=()):
    sites = []
    for call in scanner.calls_by_target.get(target, []):
        if call.owner in excluded:
            continue
        value = call.argument(index)
        kept = frozenset(atom for atom in value if atom[0] != values.ARGUMENT)
        if kept:
            sites.append(Site(call, target, kept, passed_to))
        for atom in value - kept:
            key = (call.owner, atom[1], atom[2])
            if key in visited or len(visited) >= RESOLVE_DEPTH_LIMIT:
                continue
            inner = call_sites(scanner, call.owner, atom[1], excluded, call.owner, visited + (key,))
            for site in inner:
                site.value = values.shift(site.value, atom[2])
                site.target = target
            sites.extend(inner)
            if not inner:
                sites.append(Site(call, target, frozenset(((values.RANGE, atom[2], 1, None),)), passed_to))
    return sites


class Resolver:
    def __init__(self, scanner, accepts):
        self.scanner = scanner
        self.accepts = accepts

    def resolve(self, site):
        for atom in site.value:
            self._resolve_atom(site, atom, 0)

    def _resolve_atom(self, site, atom, depth):
        kind = atom[0]
        if kind == values.RANGE:
            self._resolve_range(site, atom)
        elif kind == values.LOCAL or kind == values.ARGUMENT or depth >= RESOLVE_DEPTH_LIMIT:
            self._resolve_unknown(site, atom[-1] if kind != values.LOCAL else 0)
        else:
            self._resolve_memory(site, atom, depth)

    def _resolve_range(self, site, atom):
        _kind, start, stride, count = atom
        if count is not None:
            site.exact.update(start + stride * index for index in range(count))
        elif start > 0:
            site.bases.add((start, stride))
        else:
            site.unresolved = True

    def _resolve_unknown(self, site, offset):
        self._resolve_range(site, (values.RANGE, offset, 1, None))

    def _resolve_memory(self, site, atom, depth):
        address, offset = atom[1], atom[-1]
        stored = self.scanner.global_values.get(address, frozenset())
        initial = self._static_values(atom)
        for number in initial:
            site.exact.add(number)
        for stored_atom in values.shift(stored, offset):
            if stored_atom[0] == values.ARGUMENT:
                self._resolve_unknown(site, offset)
            else:
                self._resolve_atom(site, stored_atom, depth + 1)
        if not stored and not initial:
            self._resolve_unknown(site, offset)

    def _static_values(self, atom):
        address, offset = atom[1], atom[-1]
        stride, count = (atom[2], atom[3]) if atom[0] == values.TABLE else (4, 1)
        found = []
        for index in range(TABLE_ROW_LIMIT if count is None else count):
            position = address + stride * index
            if not self.scanner.is_initialized(position):
                break
            number = self.scanner.image.read_u32(position)
            if number == 0 or not self.accepts(number + offset):
                break
            found.append(number + offset)
        return found


def used_ids(containers):
    return set().union(*(set(entries) for entries in containers.values()))


def resource_sites(scanner, used):
    layout = scanner.layout
    excluded = set(layout.RESOURCE_REFERENCE_CALLS)
    resolver = Resolver(scanner, lambda number: number >= LOWEST_TABLE_ID and number in used)
    sites = []
    for target, index in layout.RESOURCE_REFERENCE_CALLS.items():
        sites.extend(call_sites(scanner, target, index, excluded))
    for site in sites:
        resolver.resolve(site)
    return sites


def infer_runs(sites, used):
    known = sorted({number for site in sites for number in site.exact} | {base for site in sites for base, _ in site.bases})
    runs = {}
    for start, stride in sorted({base for site in sites for base in site.bases}):
        position = bisect.bisect_left(known, start + max(stride, 1))
        boundary = known[position] if position < len(known) and stride == 1 else None
        run = []
        for index in range(RUN_LIMIT):
            number = start + stride * index
            if number not in used or (boundary is not None and number >= boundary):
                break
            run.append(number)
        runs[(start, stride)] = run
    return runs


def movie_names(text):
    if not text.lower().startswith(MOVIE_PREFIX):
        return []
    path = f"{fingerprint.MOVIE_DIRECTORY}/{text[len(MOVIE_PREFIX):].replace(':', '/')}"
    names = [path.replace(MOVIE_NUMBER_PATTERN, f"{hour:02d}").upper() for hour in MOVIE_HOURS]
    return list(dict.fromkeys(names))


def movie_text(scanner, address):
    if not scanner.is_initialized(address):
        return ""
    try:
        return scanner.image.read_c_string(address, 64).decode("latin-1")
    except ValueError:
        return ""


def movie_sites(scanner):
    resolver = Resolver(scanner, lambda number: bool(movie_names(movie_text(scanner, number))))
    found = {}
    opened = set()
    for target in scanner.layout.MOVIE_OPEN_VAS:
        for site in call_sites(scanner, target, 0):
            resolver.resolve(site)
            for number in site.exact:
                for name in movie_names(movie_text(scanner, number)):
                    found.setdefault(name, []).append((site.owner, site.address, target))
                    opened.add((site.owner, number))
    for owner, scan in scanner.scans.items():
        for number in dict.fromkeys(scan.immediates):
            if (owner, number) in opened:
                continue
            targets = {call.target for call in scan.calls} & set(scanner.layout.MOVIE_OPEN_VAS)
            for name in movie_names(movie_text(scanner, number)) if len(targets) == 1 else []:
                found.setdefault(name, []).append((owner, None, next(iter(targets))))
    return found


def line_numbers(source, scanner):
    lines = {}
    for owner, scan in scanner.scans.items():
        function = source.function_at(owner)
        if function is None:
            continue
        for target in {call.target for call in scan.calls if call.target in scanner.start_set}:
            machine = [call for call in scan.calls if call.target == target]
            listed = decomp_source.find_calls(function, source.name_at(target))
            if len(machine) == len(listed):
                lines.update((call.address, found["line"]) for call, found in zip(machine, listed))
    return lines
