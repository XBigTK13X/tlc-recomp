import bisect

from pipeline.games.rrs import compositions
from pipeline.games.rrs.research import screen_files
from pipeline.games.rrs.research.id_lists import DataBlocks, IdLists
from pipeline.tlc.research import machine_values as values
from pipeline.tlc.research.machine_sites import Resolver, Site, call_sites

LOWEST_ID = 1000
RUN_LIMIT = 200
ENGINE_NAME = "engine"
CODE_TYPES = ("ASEQ", "WAVE", "COMB", "TEXT")


class Evidence:
    def __init__(self, owner, address, note, certain):
        self.owner = owner
        self.address = address
        self.note = note
        self.certain = certain
        self.units = []


class ReferenceCollector:
    def __init__(self, scanner, link_map, resources, units):
        self.scanner = scanner
        self.layout = scanner.layout
        self.resources = resources
        self.units = units
        self.found = {}
        self.id_lists = IdLists(scanner, link_map)
        self.link_map = link_map
        self.blocks = DataBlocks(scanner, link_map)
        self.numbers = {
            type_name: {int(key.split(":")[1]) for key in entries} for type_name, entries in resources.items()
        }
        self.sites = self._code_sites()

    def add(self, unit_name, type_name, key, owner, address, note, certain):
        identity = (owner, address, note, certain)
        evidence = self.found.setdefault((type_name, key), {}).setdefault(identity, Evidence(*identity))
        if unit_name not in evidence.units:
            evidence.units.append(unit_name)

    def _reference_calls(self):
        return {**self.layout.RESOURCE_REFERENCE_CALLS, **self.layout.EXTRA_REFERENCE_CALLS}

    def _code_sites(self):
        calls = self._reference_calls()
        excluded = set(calls) | {self.layout.SEQUENCE_CACHE_VA, self.layout.SOUND_CACHE_VA}
        found = []
        for target, arguments in calls.items():
            for type_name, index in arguments:
                for site in call_sites(self.scanner, target, index, excluded):
                    self._resolve(site, type_name)
                    found.append((type_name, target, site))
        lookup = self.layout.RESOURCE_LOOKUP_VA
        for call in self.scanner.calls_by_target.get(lookup, []):
            type_name = self._type_name(call)
            if type_name not in self.resources or call.owner in excluded:
                continue
            for site in self._lookup_sites(call, excluded):
                self._resolve(site, type_name)
                found.append((type_name, lookup, site))
        return found

    def _lookup_sites(self, call, excluded):
        value = call.argument(0)
        kept = frozenset(atom for atom in value if atom[0] != values.ARGUMENT)
        sites = [Site(call, call.target, kept, None)] if kept else []
        for atom in value - kept:
            for site in call_sites(self.scanner, call.owner, atom[1], excluded, call.owner):
                site.value = values.shift(site.value, atom[2])
                sites.append(site)
        return sites

    def _resolve(self, site, type_name):
        numbers = self.numbers[type_name]
        Resolver(self.scanner, lambda number: number >= LOWEST_ID and number in numbers).resolve(site)

    def _type_name(self, call):
        address = values.constant_of(call.argument(1))
        if address is None or not self.scanner.is_initialized(address):
            return None
        return self.scanner.image.read_c_string(address, 16).decode("latin-1")

    def _base_runs(self, type_name, unit):
        sites = [site for kind, _target, site in self.sites if kind == type_name and site.owner in unit.depths]
        known = sorted({number for site in sites for number in site.exact} | {base for site in sites for base, _ in site.bases})
        runs = {}
        for start, stride in {base for site in sites for base in site.bases if base[0] >= LOWEST_ID}:
            position = bisect.bisect_right(known, start)
            end = known[position] if position < len(known) and stride == 1 else start + stride * RUN_LIMIT
            run = []
            for number in range(start, end, max(stride, 1)):
                keys = screen_files.find_keys(self.resources, unit.variants, type_name, number)
                if not keys:
                    break
                run.extend(keys)
            runs[(start, stride)] = run
        return runs

    def _collect_code(self, unit):
        runs = {type_name: self._base_runs(type_name, unit) for type_name in self.resources}
        for type_name, target, site in self.sites:
            if site.owner not in unit.depths:
                continue
            role = self.layout.ROLE_NAMES[target]
            for number in sorted(site.exact):
                for key in screen_files.find_keys(self.resources, unit.variants, type_name, number):
                    note = role if len(site.exact) == 1 else f"{role}, one of {len(site.exact)}"
                    self.add(unit.name, type_name, key, site.owner, site.address, note, True)
            for base in site.bases:
                for key in runs[type_name].get(base, []):
                    self.add(unit.name, type_name, key, site.owner, site.address, f"{role}, inferred from {base[0]} + ?", False)

    def _accepts(self, unit, type_name):
        available = {}

        def accepts(number):
            if number not in available:
                available[number] = bool(screen_files.find_keys(self.resources, unit.variants, type_name, number))
            return available[number]

        return accepts

    def _collect_lists(self, unit):
        accepts = self._accepts(unit, "WAVE")
        for owner in unit.depths:
            direct = {reference.number for reference in self.link_map.references.get(owner, [])}
            for address, numbers in self.id_lists.for_function(owner, accepts).items():
                certain = address not in direct or not self.id_lists.is_plain_number(address)
                for number in dict.fromkeys(numbers):
                    for key in screen_files.find_keys(self.resources, unit.variants, "WAVE", number):
                        self.add(unit.name, "WAVE", key, owner, None, f"word list at {address:08x}", certain)

    def _collect_code_numbers(self, unit):
        for owner in unit.depths:
            for number in dict.fromkeys(self.scanner.scans[owner].immediates):
                if number < LOWEST_ID or number > 0x7FFF:
                    continue
                for type_name in CODE_TYPES:
                    for key in screen_files.find_keys(self.resources, unit.variants, type_name, number):
                        self.add(unit.name, type_name, key, owner, None, "number in code", False)

    def _collect_blocks(self, unit):
        for block in self.blocks.blocks:
            owner = next((address for address in block.owners if address in unit.depths), None)
            if owner is None:
                continue
            for number in block.numbers:
                for type_name in CODE_TYPES:
                    for key in screen_files.find_keys(self.resources, unit.variants, type_name, number):
                        self.add(unit.name, type_name, key, owner, None, f"number in the data at {block.start:08x}", False)

    def _collect_tables(self, unit):
        for variant in unit.variants:
            for type_name, numbers in (("COMB", variant.compositions), ("WAVE", variant.music)):
                for number in numbers:
                    key = screen_files.find_key(self.resources, variant, type_name, number)
                    if key is not None:
                        self.add(unit.name, type_name, key, unit.root, None, f"room table {variant.label}", True)
            if unit.name == screen_files.SKILLWAY:
                room_file = variant.files[-1]
                for key in self.resources["COMB"]:
                    if key.startswith(f"{room_file}:"):
                        self.add(unit.name, "COMB", key, unit.root, None, "in the room file", False)

    def _collect_compositions(self, unit):
        for type_name, key in list(self.found):
            if type_name != "COMB":
                continue
            evidence = [item for item in self.found[(type_name, key)].values() if unit.name in item.units]
            if evidence:
                self._expand_composition(unit, key, any(item.certain for item in evidence))

    def _expand_composition(self, unit, key, certain):
        composition = compositions.parse(self.resources["COMB"][key])
        file_name, number = key.split(":")
        for variant in unit.variants:
            if screen_files.find_key(self.resources, variant, "COMB", int(number)) != key:
                continue
            wanted = [("ASEQ", composition["backdrop"], "backdrop", certain), ("RRGB", composition["palette"], "palette", certain)]
            for row in composition["rows"]:
                if row["kind"] == compositions.SEQUENCE:
                    wanted.append(("ASEQ", row["number"], "row", certain))
                elif row["kind"] == compositions.SEQUENCE_REGION:
                    wanted.append(("ASEQ", row["number"], "listed row", False))
                wanted.extend(("WAVE", entry["sound"], "row sound", certain) for entry in row["sounds"])
            for type_name, wanted_number, role, is_certain in wanted:
                found = screen_files.find_key(self.resources, variant, type_name, wanted_number)
                if found is not None:
                    self.add(unit.name, type_name, found, unit.root, None, f"{role} of COMB {key}", is_certain)

    def _collect_lips(self, unit):
        if self.layout.LIPS_LOAD_VA not in unit.depths:
            return
        for type_name, key in list(self.found):
            if type_name != "WAVE":
                continue
            evidence = [item for item in self.found[(type_name, key)].values() if unit.name in item.units]
            if not evidence:
                continue
            number = int(key.split(":")[1])
            for found in screen_files.find_keys(self.resources, unit.variants, "LIPS", number):
                self.add(unit.name, "LIPS", found, unit.root, None, "lips of the spoken line", any(item.certain for item in evidence))

    def _collect_engine(self):
        owned = {address for unit in self.units for address in unit.depths}
        variants = screen_files.variants_for(self.scanner.image, ENGINE_NAME)
        for type_name, target, site in self.sites:
            if site.owner in owned:
                continue
            for number in sorted(site.exact):
                for key in screen_files.find_keys(self.resources, variants, type_name, number):
                    self.add(ENGINE_NAME, type_name, key, site.owner, site.address, self.layout.ROLE_NAMES[target], True)

    def collect(self):
        self._collect_engine()
        for unit in self.units:
            self._collect_code(unit)
            self._collect_lists(unit)
            self._collect_code_numbers(unit)
            self._collect_blocks(unit)
            self._collect_tables(unit)
            self._collect_compositions(unit)
            self._collect_lips(unit)
        return self.found

    def movies(self):
        names = {}
        for index in range(self.layout.MOVIE_NAME_COUNT):
            address = self.scanner.image.read_u32(self.layout.MOVIE_NAME_TABLE_VA + 4 * index)
            names[self.scanner.image.read_c_string(address, 32).decode("latin-1").lower().split(".")[0]] = index
        owners = [call.owner for call in self.scanner.calls_by_target[self.layout.MOVIE_CREATE_VA]]
        return {name: [(index, owner) for owner in owners] for name, index in names.items()}
