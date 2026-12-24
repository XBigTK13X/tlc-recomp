from capstone import CS_ARCH_X86, CS_MODE_32, Cs
from capstone.x86 import X86_OP_IMM, X86_OP_MEM

from pipeline.tlc.research import machine_instructions as instructions, machine_values as values

CODE_SECTION = "CODE"
DATA_SECTION = "DATA"
FIRST_ARGUMENT_OFFSET = 8
STACK_RESERVE_LIMIT = 0x80
COMPUTED_MNEMONICS = ("mov", "lea", "add", "sub", "inc", "dec", "xor", "and", "shl", "imul")
EXTENSION_MNEMONICS = ("movsx", "movzx")
ACCUMULATOR_EXTENSIONS = ("cwde", "cbw")


class Call:
    def __init__(self, owner, address, target, arguments):
        self.owner = owner
        self.address = address
        self.target = target
        self.arguments = arguments
        self.rectangle = None

    def argument(self, index):
        return self.arguments[index] if index < len(self.arguments) else values.UNKNOWN


class FunctionScan:
    def __init__(self):
        self.calls = []
        self.immediates = []
        self.stores = []
        self.returned = frozenset()


class MachineState:
    def __init__(self, slots=None, pushes=None):
        self.slots = dict(slots or {})
        self.pushes = list(pushes or [])

    def copy(self):
        return MachineState(self.slots, self.pushes)

    def get(self, key):
        if key in self.slots:
            return self.slots[key]
        if isinstance(key, int) and key >= FIRST_ARGUMENT_OFFSET and key % 4 == 0:
            return values.argument((key - FIRST_ARGUMENT_OFFSET) // 4)
        return values.UNKNOWN

    def merge(self, other):
        merged = MachineState(None, self.pushes)
        for key in self.slots.keys() | other.slots.keys():
            merged.slots[key] = values.join(self.get(key), other.get(key))
        if len(self.pushes) == len(other.pushes):
            merged.pushes = [values.join(first, second) for first, second in zip(self.pushes, other.pushes)]
        return merged


class CodeScanner:
    def __init__(self, image, functions, layout):
        self.image = image
        self.layout = layout
        self.random_address = getattr(layout, "RANDOM_VA", None)
        self.rectangle_arguments = getattr(layout, "RECTANGLE_ARGUMENTS", {})
        self.value_sizes = (2, 4) if getattr(layout, "TRACK_WORD_VALUES", False) else (4,)
        self.tracks_words = 2 in self.value_sizes
        self.decoder = Cs(CS_ARCH_X86, CS_MODE_32)
        self.decoder.detail = True
        self.decoder.skipdata = True
        section = image.section(CODE_SECTION)
        code_end = section["start_va"] + section["raw_size"]
        self.starts = sorted(function.address for function in functions)
        self.start_set = set(self.starts)
        self.scans = {}
        self.first_instructions = {}
        for start, end in zip(self.starts, self.starts[1:] + [code_end]):
            code = instructions.decode(self.decoder, image, start, end)
            self.scans[start] = FunctionScan()
            if code.instructions:
                self.first_instructions[start] = code.instructions[0].mnemonic
                FunctionReader(self, start, code, self.scans[start]).run()
        self.calls_by_target = {}
        for start in self.starts:
            for call in self.scans[start].calls:
                self.calls_by_target.setdefault(call.target, []).append(call)
        self.global_values = self._collect_globals()

    def is_data(self, address):
        return address >= 0 and self.image.section_of(address) == DATA_SECTION

    def is_initialized(self, address):
        section = self.image.section(DATA_SECTION)
        return section["start_va"] <= address <= section["start_va"] + section["raw_size"] - 4

    def callees(self, address):
        scan = self.scans[address]
        found = {call.target for call in scan.calls} | set(scan.immediates)
        return sorted(found & self.start_set)

    def _collect_globals(self):
        stored = {}
        for scan in self.scans.values():
            for address, value in scan.stores:
                stored[address] = stored.get(address, frozenset()) | value
            for value in scan.immediates:
                if self.is_data(value):
                    stored[value] = stored.get(value, frozenset()) | values.UNKNOWN
        return stored


class FunctionReader:
    def __init__(self, scanner, owner, code, result):
        self.scanner = scanner
        self.layout = scanner.layout
        self.owner = owner
        self.code = code
        self.result = result
        self.state = MachineState()
        self.pending = {}
        self.reachable = True

    def run(self):
        for instruction in self.code.instructions:
            self._enter(instruction.address)
            self._collect_immediates(instruction)
            self._step(instruction)

    def _enter(self, address):
        waiting = self.pending.pop(address, [])
        for other in waiting:
            self.state = self.state.merge(other) if self.reachable else other.copy()
            self.reachable = True
        loop = self.code.loops.get(address)
        if loop is not None:
            self._enter_loop(loop)
        self.reachable = True

    def _enter_loop(self, loop):
        changed = set()
        for instruction in loop:
            changed |= instructions.written_keys(instruction)
        for key in changed:
            self.state.slots[key] = self._loop_value(loop, key)

    def _loop_value(self, loop, key):
        start = values.constant_of(self.state.get(key))
        step = instructions.loop_step(loop, key)
        limit = instructions.loop_limit(loop, key)
        if start is None or step is None:
            return values.UNKNOWN
        if limit is None or limit <= start:
            return frozenset(((values.RANGE, start, step, None),))
        return values.counted(start, step, (limit - start + step - 1) // step)

    def _collect_immediates(self, instruction):
        if instruction.mnemonic == "call" or instruction.mnemonic.startswith("j"):
            return
        for operand in instruction.operands:
            if operand.type == X86_OP_IMM:
                self.result.immediates.append(operand.imm & 0xFFFFFFFF)

    def _address(self, instruction, memory):
        value = values.constant(memory.disp)
        base = instruction.reg_name(memory.base) if memory.base else None
        index = instruction.reg_name(memory.index) if memory.index else None
        if base == "ebp":
            value = values.local_address(memory.disp)
        elif base is not None and base == index:
            return values.add(value, values.scale(self.state.get(base), memory.scale + 1))
        elif base is not None:
            value = values.add(value, self.state.get(base))
        if index is not None:
            value = values.add(value, values.scale(self.state.get(index), memory.scale))
        return value

    def _load(self, address_value, size):
        result = frozenset()
        for atom in address_value:
            if atom[0] == values.LOCAL and size in self.scanner.value_sizes:
                result |= self.state.get(atom[1])
            elif atom[0] == values.RANGE and size == 4 and self.scanner.is_data(atom[1]):
                if atom[3] == 1:
                    result |= values.global_value(atom[1])
                else:
                    result |= values.table_value(atom[1], atom[2] if atom[2] % 4 == 0 else 4, atom[3])
            else:
                result |= values.UNKNOWN
        return result

    def _value(self, instruction, operand):
        if operand.type == X86_OP_IMM:
            return values.constant(operand.imm)
        if operand.type == X86_OP_MEM:
            return self._load(self._address(instruction, operand.mem), operand.size)
        if operand.size not in self.scanner.value_sizes:
            return values.UNKNOWN
        return self.state.get(instructions.register_name(instruction, operand.reg))

    def _store(self, address_value, value):
        for atom in address_value:
            if atom[0] == values.LOCAL:
                self.state.slots[atom[1]] = value
            elif atom[0] == values.RANGE and self.scanner.is_data(atom[1]):
                self.result.stores.append((atom[1], value))

    def _write(self, instruction, value):
        operand = instruction.operands[0]
        if operand.size not in self.scanner.value_sizes:
            value = values.UNKNOWN
        if operand.type == X86_OP_MEM:
            self._store(self._address(instruction, operand.mem), value)
        else:
            self.state.slots[instructions.register_name(instruction, operand.reg)] = value

    def _step(self, instruction):
        mnemonic = instruction.mnemonic
        if mnemonic.startswith("j"):
            self._jump(instruction)
        elif mnemonic in ("ret", "retn"):
            self.result.returned |= self.state.get("eax")
            self.reachable = False
        elif mnemonic == "call":
            self._call(instruction)
        elif mnemonic == "push":
            self.state.pushes.append(self._value(instruction, instruction.operands[0]))
        elif mnemonic == "pop":
            self._pop(instruction)
        elif self._moves_stack(instruction):
            self._adjust_stack(instruction)
        elif mnemonic in COMPUTED_MNEMONICS:
            self._write(instruction, self._computed(instruction))
        elif self.scanner.tracks_words and mnemonic in EXTENSION_MNEMONICS:
            self._write(instruction, self._value(instruction, instruction.operands[1]))
        elif self.scanner.tracks_words and mnemonic in ACCUMULATOR_EXTENSIONS:
            return
        elif mnemonic in ("idiv", "div"):
            self._divide(instruction)
        elif mnemonic not in ("cmp", "test"):
            for key in instructions.written_keys(instruction):
                self.state.slots[key] = values.UNKNOWN

    def _moves_stack(self, instruction):
        operands = instruction.operands
        return bool(operands) and instructions.is_full_register(instruction, operands[0]) and (
            instruction.reg_name(operands[0].reg) == "esp"
        )

    def _adjust_stack(self, instruction):
        if instruction.mnemonic == "add" and instruction.operands[1].type == X86_OP_IMM:
            amount = instruction.operands[1].imm
            if 0 < amount <= STACK_RESERVE_LIMIT:
                del self.state.pushes[-(amount // 4) :]

    def _computed(self, instruction):
        operands = instruction.operands
        mnemonic = instruction.mnemonic
        if mnemonic == "mov":
            return self._value(instruction, operands[1])
        if mnemonic == "lea":
            return self._address(instruction, operands[1].mem)
        if mnemonic == "imul":
            if len(operands) < 3:
                return values.UNKNOWN
            return values.scale(self._value(instruction, operands[1]), operands[2].imm)
        current = self._value(instruction, operands[0])
        if mnemonic in ("inc", "dec"):
            return values.shift(current, 1 if mnemonic == "inc" else -1)
        if mnemonic == "add":
            return values.add(current, self._value(instruction, operands[1]))
        amount = values.constant_of(self._value(instruction, operands[1]))
        if mnemonic == "xor" and operands[0].type == operands[1].type and operands[0].reg == operands[1].reg:
            return values.constant(0)
        if amount is None:
            return values.UNKNOWN
        if mnemonic == "sub":
            return values.shift(current, -amount)
        if mnemonic == "shl":
            return values.scale(current, 1 << (amount & 31))
        if mnemonic == "and" and amount > 0 and amount & (amount + 1) == 0:
            return values.counted(0, 1, amount + 1)
        return values.UNKNOWN

    def _divide(self, instruction):
        divisor = values.constant_of(self._value(instruction, instruction.operands[0]))
        self.state.slots["eax"] = values.UNKNOWN
        self.state.slots["edx"] = values.counted(0, 1, divisor) if divisor and divisor > 0 else values.UNKNOWN

    def _pop(self, instruction):
        value = self.state.pushes.pop() if self.state.pushes else values.UNKNOWN
        operand = instruction.operands[0]
        if instructions.is_full_register(instruction, operand):
            name = instructions.register_name(instruction, operand.reg)
            if name != "ebp":
                self.state.slots[name] = value

    def _jump(self, instruction):
        for target in self.code.tables.get(instruction.address, []):
            self.pending.setdefault(target, []).append(self.state.copy())
        target = instructions.jump_target(instruction)
        if target is not None and target > instruction.address:
            self.pending.setdefault(target, []).append(self.state.copy())
        if instruction.mnemonic == "jmp":
            self.reachable = False

    def _rectangle(self, address_value):
        displacement = values.local_of(address_value)
        if displacement is None:
            return None
        return [self.state.get(displacement + 4 * index) for index in range(4)]

    def _call(self, instruction):
        operand = instruction.operands[0]
        target = operand.imm & 0xFFFFFFFF if operand.type == X86_OP_IMM else None
        call = Call(self.owner, instruction.address, target, list(reversed(self.state.pushes)))
        self.result.calls.append(call)
        rectangle_index = self.scanner.rectangle_arguments.get(target)
        if rectangle_index is not None:
            call.rectangle = self._rectangle(call.argument(rectangle_index))
        for value in call.arguments[: self.layout.CALL_ARGUMENT_LIMIT]:
            displacement = values.local_of(value)
            if displacement is not None:
                self.state.slots[displacement] = values.UNKNOWN
        for register in instructions.CLOBBERED_BY_CALL:
            self.state.slots[register] = values.UNKNOWN
        if target == self.layout.RECTANGLE_SET_VA:
            for index in range(4):
                self._store(values.shift(call.argument(0), 4 * index), call.argument(index + 1))
        elif target is not None and target == self.scanner.random_address:
            count = values.constant_of(call.argument(0))
            if count is not None and count > 0:
                self.state.slots["eax"] = values.counted(0, 1, count)
