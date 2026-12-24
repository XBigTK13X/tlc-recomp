from capstone.x86 import X86_OP_IMM, X86_OP_MEM

from pipeline.tlc.research import machine_instructions

MEMBER_POINTER_SIZE = 24
STUB_SIZE = 5
INDEXED = "indexed"
LOADED = "loaded"
IMMEDIATE = "immediate"
OBJECT_CALLBACK = "object callback"
PLAIN_FUNCTION = "plain function"


class DataReference:
    def __init__(self, address, number, kind, next_call):
        self.address = address
        self.number = number
        self.kind = kind
        self.next_call = next_call


class Link:
    def __init__(self, owner, address, handler, role):
        self.owner = owner
        self.address = address
        self.handler = handler
        self.role = role


def _operand_number(operand):
    if operand.type == X86_OP_IMM:
        return operand.imm & 0xFFFFFFFF, IMMEDIATE
    if operand.type == X86_OP_MEM:
        indexed = operand.mem.base or operand.mem.index
        return operand.mem.disp & 0xFFFFFFFF, INDEXED if indexed else LOADED
    return None, None


class LinkMap:
    def __init__(self, scanner, sizes, classes):
        self.scanner = scanner
        self.sizes = sizes
        self.vtables = {record["address"]: record for record in classes}
        self.vtable_words = {
            record["address"] + 4 * slot for record in classes for slot in range(len(record["methods"]))
        }
        self.references = {}
        self.links = {}
        self.classes_used = {}
        for start, end in zip(scanner.starts, scanner.starts[1:]):
            if self.is_game(start):
                self.references[start] = self._data_references(start, end)
        self.referenced = {found.number for group in self.references.values() for found in group}
        for start in self.references:
            self.links[start] = self._links(start)
            self.classes_used[start] = list(
                dict.fromkeys(found.number for found in self.references[start] if found.number in self.vtables)
            )

    def is_game(self, address):
        return self.scanner.layout.GAME_CODE_START_VA <= address < self.scanner.layout.ENGINE_CODE_START_VA

    def _data_references(self, start, end):
        code = machine_instructions.decode(self.scanner.decoder, self.scanner.image, start, end).instructions
        found = []
        next_call = None
        for instruction in reversed(code):
            if instruction.mnemonic == "call":
                target = instruction.operands[0]
                next_call = target.imm & 0xFFFFFFFF if target.type == X86_OP_IMM else None
            if instruction.mnemonic == "call" or instruction.mnemonic.startswith("j"):
                continue
            for operand in instruction.operands:
                number, kind = _operand_number(operand)
                if number is not None and self.scanner.is_initialized(number):
                    found.append(DataReference(instruction.address, number, kind, next_call))
        return list(reversed(found))

    def _is_handler(self, address):
        return address not in self.vtable_words and self.scanner.image.read_u32(address) in self.sizes

    def _handler_at(self, found):
        if found.number in self.vtable_words or found.kind == INDEXED:
            return None
        span = MEMBER_POINTER_SIZE if found.kind == IMMEDIATE else 4
        for address in range(found.number, found.number + span, 4):
            if self.scanner.is_initialized(address) and self._is_handler(address):
                handler = self.scanner.image.read_u32(address)
                return handler if self.sizes[handler] > STUB_SIZE else None
        return None

    def _links(self, start):
        result = {}
        for found in self.references[start]:
            handler = self._handler_at(found)
            if handler is not None and self.is_game(handler):
                role = self.scanner.layout.LINK_ROLES.get(found.next_call, OBJECT_CALLBACK)
                result.setdefault((handler, role), Link(start, found.address, handler, role))
        for handler in dict.fromkeys(self.scanner.scans[start].immediates):
            if handler in self.scanner.start_set and self.is_game(handler):
                result.setdefault((handler, PLAIN_FUNCTION), Link(start, None, handler, PLAIN_FUNCTION))
        return list(result.values())

    def handlers(self, address):
        return [link.handler for link in self.links.get(address, [])]

    def methods(self, address):
        return [
            method
            for vtable in self.classes_used.get(address, [])
            for method in self.vtables[vtable]["methods"]
            if self.is_game(method)
        ]
