from pipeline.games.rrf import fingerprint
from pipeline.tlc.research.machine_sites import Resolver, call_sites

LOWEST_TABLE_ID = 100
MOVIE_PREFIX = "movies:"
MOVIE_NUMBER_PATTERN = "%02d"
MOVIE_HOURS = range(1, 13)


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
