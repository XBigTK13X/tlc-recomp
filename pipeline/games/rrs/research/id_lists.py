LIST_WORD_LIMIT = 256
TABLE_ROW_LIMIT = 256
LOWEST_ID = 1000


class IdLists:
    def __init__(self, scanner, link_map):
        self.scanner = scanner
        self.link_map = link_map

    def _words(self, address):
        words = []
        for index in range(LIST_WORD_LIMIT):
            position = address + 2 * index
            if not self.scanner.is_initialized(position):
                return None
            word = int.from_bytes(self.scanner.image.read_bytes(position, 2), "little", signed=True)
            if word == 0:
                return words
            words.append(word)
        return None

    def read(self, address, accepts):
        words = self._words(address)
        if words is None:
            return []
        numbers = [word for word in words if word > 0]
        if any(number < LOWEST_ID or not accepts(number) for number in numbers):
            return []
        return numbers

    def is_plain_number(self, address):
        return len(self._words(address)) == 1

    def _table_lists(self, address, accepts, depth):
        found = {}
        for index in range(TABLE_ROW_LIMIT):
            position = address + 4 * index
            if not self.scanner.is_initialized(position):
                break
            if index and position in self.link_map.referenced:
                break
            target = self.scanner.image.read_u32(position)
            if target == 0:
                continue
            if not self.scanner.is_initialized(target):
                break
            numbers = self.read(target, accepts)
            if numbers:
                found[target] = numbers
            elif depth:
                found.update(self._table_lists(target, accepts, depth - 1))
        return found

    def for_function(self, address, accepts):
        found = {}
        for number in dict.fromkeys(item.number for item in self.link_map.references.get(address, [])):
            numbers = self.read(number, accepts)
            if numbers:
                found[number] = numbers
            elif number % 4 == 0 and number not in self.link_map.vtable_words:
                found.update(self._table_lists(number, accepts, 1))
        return found


class DataBlock:
    def __init__(self, start, owners, numbers):
        self.start = start
        self.owners = owners
        self.numbers = numbers


class DataBlocks:
    def __init__(self, scanner, link_map):
        owners = {}
        for owner, references in link_map.references.items():
            for reference in references:
                owners.setdefault(reference.number, set()).add(owner)
        section = scanner.image.section("DATA")
        end = section["start_va"] + section["raw_size"]
        limit = max(link_map.vtable_words) + 4
        starts = sorted(address for address in owners if address < limit)
        self.blocks = []
        for position, start in enumerate(starts):
            following = starts[position + 1] if position + 1 < len(starts) else end
            nearby = owners[start] | owners.get(following, set())
            numbers = self._numbers(scanner.image, start, min(following, end))
            if numbers:
                self.blocks.append(DataBlock(start, sorted(nearby), numbers))

    def _numbers(self, image, start, end):
        content = image.read_bytes(start, end - start)
        words = (int.from_bytes(content[offset : offset + 2], "little", signed=True) for offset in range(0, len(content) - 1, 2))
        return sorted({word for word in words if word >= LOWEST_ID})
