import bisect
import re
import struct

from capstone import CS_ARCH_X86, CS_MODE_32, Cs
from capstone.x86 import X86_OP_IMM, X86_OP_MEM, X86_OP_REG

NAME_PATTERN = re.compile(r"(ANI|SND|BCK|STR|CUR)_[A-Za-z0-9_%.]+")
SKIPPED_JUMP_LIMIT = 8
CLOBBERED_BY_CALL = ("eax", "ecx", "edx")
THIS = ("this",)


class FunctionScan:
    def __init__(self):
        self.calls = []
        self.pointers = []
        self.names = []
        self.vtables = []
        self.regions = []
        self.delegates = []
        self.bindings = []


class CodeScanner:
    def __init__(self, image, functions, layout):
        self.image = image
        self.layout = layout
        self.decoder = Cs(CS_ARCH_X86, CS_MODE_32)
        self.decoder.detail = True
        self.decoder.skipdata = True
        text_section = image.section(".text")
        self.text_start = text_section["start_va"]
        self.text_end = self.text_start + min(text_section["virtual_size"], text_section["raw_size"])
        self._find_entries(sorted(function.address for function in functions))
        self._scans = {}

    def _find_entries(self, candidates):
        referenced = set()
        code = self.image.read_bytes(self.text_start, self.text_end - self.text_start)
        for instruction in self.decoder.disasm(code, self.text_start):
            if instruction.id == 0:
                continue
            if instruction.mnemonic in ("call", "push", "mov"):
                for operand in instruction.operands:
                    if operand.type == X86_OP_IMM:
                        referenced.add(operand.imm & 0xFFFFFFFF)
        for section_name in (".rdata", ".data"):
            section = self.image.section(section_name)
            length = min(section["virtual_size"], section["raw_size"]) // 4
            referenced.update(self.image.read_u32_array(section["start_va"], length))
        self.starts = []
        self.fragments = {}
        for address in candidates:
            if address in referenced or not self.starts or not self.is_game_address(address):
                self.starts.append(address)
            else:
                self.fragments.setdefault(self.starts[-1], []).append(address)
        self.start_set = set(self.starts)

    def is_game_address(self, value):
        return self.layout.GAME_CODE_START_VA <= value < self.layout.GAME_CODE_END_VA

    def name_string(self, value):
        section = self.image.section_of(value)
        if section is None or section == ".text":
            return None
        if self._byte_before(value) != 0:
            return None
        try:
            text = self.image.read_c_string(value, 64).decode("latin-1")
        except ValueError:
            return None
        return text if NAME_PATTERN.fullmatch(text) else None

    def _byte_before(self, value):
        try:
            return self.image.read_u8(value - 1)
        except ValueError:
            return 0

    def scan(self, address):
        if address not in self._scans:
            self._scans[address] = self._scan(address)
        return self._scans[address]

    def _scan(self, address):
        position = bisect.bisect_right(self.starts, address)
        end = self.starts[position] if position < len(self.starts) else self.text_end
        code = self.image.read_bytes(address, end - address)
        result = FunctionScan()
        state = {"registers": {"ecx": THIS}, "regions": result.regions, "pushes": [], "pointer": None, "name": None}
        skip_until = 0
        for instruction in self.decoder.disasm(code, address):
            if instruction.address < skip_until or instruction.id == 0:
                continue
            self._collect_constants(instruction, result, state)
            mnemonic = instruction.mnemonic
            if mnemonic == "jmp" and instruction.operands[0].type == X86_OP_IMM:
                target = instruction.operands[0].imm
                if 0 < target - (instruction.address + instruction.size) <= SKIPPED_JUMP_LIMIT:
                    skip_until = target
            elif mnemonic == "call":
                self._call(instruction, result, state)
            elif mnemonic == "push":
                state["pushes"].append(self._value(instruction, instruction.operands[0], state))
            elif mnemonic in ("mov", "lea", "xor"):
                self._move(instruction, state)
        return result

    def _collect_constants(self, instruction, result, state):
        if instruction.mnemonic == "call" or instruction.mnemonic.startswith("j"):
            return
        for operand in instruction.operands:
            if operand.type == X86_OP_IMM:
                value = operand.imm & 0xFFFFFFFF
            elif operand.type == X86_OP_MEM:
                value = operand.mem.disp & 0xFFFFFFFF
            else:
                continue
            if self.is_game_address(value):
                if value in self.start_set:
                    result.pointers.append(value)
                if operand.type == X86_OP_IMM:
                    state["pointer"] = value
                continue
            text = self.name_string(value)
            if text is not None:
                result.names.append(text)
                state["name"] = text
            elif operand.type == X86_OP_IMM and self._is_vtable(value):
                result.vtables.append(value)

    def _is_vtable(self, value):
        if self.image.section_of(value) != ".rdata":
            return False
        try:
            return self.image.read_u32(value) in self.start_set
        except ValueError:
            return False

    def _value(self, instruction, operand, state):
        if operand.type == X86_OP_IMM:
            return ("number", struct.unpack("<i", struct.pack("<I", operand.imm & 0xFFFFFFFF))[0])
        if operand.type == X86_OP_REG:
            return state["registers"].get(instruction.reg_name(operand.reg))
        memory = operand.mem
        base = instruction.reg_name(memory.base) if memory.base else None
        if base in (None, "esp") or state["registers"].get(base) != THIS:
            return None
        return ("array" if memory.index else "member", memory.disp)

    def _move(self, instruction, state):
        destination, source = instruction.operands[0], instruction.operands[1]
        if instruction.mnemonic == "xor":
            if destination.type == X86_OP_REG and source.type == X86_OP_REG and destination.reg == source.reg:
                state["registers"][instruction.reg_name(destination.reg)] = ("number", 0)
            return
        value = self._value(instruction, source, state)
        if destination.type == X86_OP_MEM and source.type == X86_OP_REG and value and value[0] == "number":
            if value[1] in self.start_set and self.is_game_address(value[1]):
                state["pointer"] = value[1]
        if destination.type == X86_OP_REG:
            state["registers"][instruction.reg_name(destination.reg)] = value
            return
        memory = destination.mem
        base = instruction.reg_name(memory.base) if memory.base else None
        if base not in (None, "esp") and state["registers"].get(base) == THIS and value and value[0] == "region":
            state["regions"][value[1]]["member"] = memory.disp

    def _call(self, instruction, result, state):
        operand = instruction.operands[0]
        registers = state["registers"]
        target_object = registers.get("ecx")
        returned = None
        if operand.type == X86_OP_IMM:
            target = operand.imm
            result.calls.append(target)
            if target in self.layout.HOTSPOT_CREATE_VAS:
                count = self.layout.HOTSPOT_ARGUMENT_COUNT
                arguments = list(reversed(state["pushes"][-count:]))
                numbers = [value[1] if value and value[0] == "number" else None for value in arguments]
                numbers += [None] * (count - len(numbers))
                returned = ("region", len(result.regions))
                result.regions.append({"rectangle": numbers[:4], "member": None, "address": instruction.address})
            elif target == self.layout.HOTSPOT_FROM_RECTANGLE_VA:
                returned = ("region", len(result.regions))
                result.regions.append({"rectangle": [None] * 4, "member": None, "address": instruction.address})
            elif target in self.layout.DELEGATE_SETTER_VAS:
                result.delegates.append(
                    {"event": self.layout.DELEGATE_SETTER_VAS[target], "target": state["pointer"], "object": target_object}
                )
        elif operand.type == X86_OP_MEM and operand.mem.disp == self.layout.ANIMATION_NAME_SLOT:
            if state["name"] is not None and state["name"].startswith("ANI_"):
                result.bindings.append((target_object, state["name"]))
                state["name"] = None
        state["pushes"] = []
        for register in CLOBBERED_BY_CALL:
            registers.pop(register, None)
        if returned:
            registers["eax"] = returned
