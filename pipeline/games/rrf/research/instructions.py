from capstone.x86 import X86_OP_IMM, X86_OP_MEM, X86_OP_REG

REGISTER_ALIASES = {
    alias: full
    for full, aliases in {
        "eax": ("eax", "ax", "al", "ah"),
        "ebx": ("ebx", "bx", "bl", "bh"),
        "ecx": ("ecx", "cx", "cl", "ch"),
        "edx": ("edx", "dx", "dl", "dh"),
        "esi": ("esi", "si"),
        "edi": ("edi", "di"),
        "ebp": ("ebp", "bp"),
        "esp": ("esp", "sp"),
    }.items()
    for alias in aliases
}
CLOBBERED_BY_CALL = ("eax", "ecx", "edx")
INCLUSIVE_JUMPS = ("jle", "jg", "jbe", "ja")
EXCLUSIVE_JUMPS = ("jl", "jge", "jb", "jae", "jne", "je")


class FunctionCode:
    def __init__(self, instructions, tables):
        self.instructions = instructions
        self.tables = tables
        self.loops = self._find_loops()

    def _find_loops(self):
        loops = {}
        for position, instruction in enumerate(self.instructions):
            target = jump_target(instruction)
            if target is not None and self.instructions[0].address <= target <= instruction.address:
                loops[target] = max(position, loops.get(target, 0))
        starts = {instruction.address: position for position, instruction in enumerate(self.instructions)}
        return {target: self.instructions[starts[target] : end + 1] for target, end in loops.items() if target in starts}


def jump_target(instruction):
    if not instruction.mnemonic.startswith("j") or instruction.operands[0].type != X86_OP_IMM:
        return None
    return instruction.operands[0].imm & 0xFFFFFFFF


def register_name(instruction, register):
    return REGISTER_ALIASES.get(instruction.reg_name(register))


def is_full_register(instruction, operand):
    return operand.type == X86_OP_REG and operand.size == 4


def written_registers(instruction):
    if instruction.mnemonic == "call":
        return set(CLOBBERED_BY_CALL)
    names = {register_name(instruction, register) for register in instruction.regs_access()[1]}
    return names - {None, "esp", "ebp"}


def written_local(instruction):
    if instruction.mnemonic in ("push", "call", "cmp", "test") or not instruction.operands:
        return None
    operand = instruction.operands[0]
    if operand.type != X86_OP_MEM or operand.mem.index or not operand.mem.base:
        return None
    if instruction.reg_name(operand.mem.base) != "ebp":
        return None
    return operand.mem.disp


def written_keys(instruction):
    keys = written_registers(instruction)
    local = written_local(instruction)
    return keys if local is None else keys | {local}


def operand_key(instruction, operand):
    if operand.type == X86_OP_REG:
        return register_name(instruction, operand.reg)
    if operand.type == X86_OP_MEM and operand.mem.base and not operand.mem.index:
        if instruction.reg_name(operand.mem.base) == "ebp":
            return operand.mem.disp
    return None


def loop_step(loop, key):
    writers = [instruction for instruction in loop if key in written_keys(instruction)]
    if len(writers) != 1:
        return None
    writer = writers[0]
    if writer.mnemonic == "inc":
        return 1
    if writer.mnemonic == "add" and writer.operands[1].type == X86_OP_IMM and writer.operands[1].imm > 0:
        return writer.operands[1].imm
    return None


def loop_limit(loop, key):
    for instruction, following in zip(loop, loop[1:]):
        if instruction.mnemonic != "cmp" or instruction.operands[1].type != X86_OP_IMM:
            continue
        if operand_key(instruction, instruction.operands[0]) != key:
            continue
        if following.mnemonic in INCLUSIVE_JUMPS:
            return instruction.operands[1].imm + 1
        if following.mnemonic in EXCLUSIVE_JUMPS:
            return instruction.operands[1].imm
    return None


def _table_targets(image, table, start, end):
    targets = []
    while start <= table < end:
        value = image.read_u32(table)
        if not start <= value < end:
            break
        targets.append(value)
        table += 4
    return targets


def _table_address(instruction):
    if instruction.mnemonic != "jmp" or instruction.operands[0].type != X86_OP_MEM:
        return None
    memory = instruction.operands[0].mem
    return memory.disp & 0xFFFFFFFF if memory.scale == 4 and memory.index else None


def decode(decoder, image, start, end):
    decoded = []
    tables = {}
    targets = set()
    position = start
    while position < end:
        restart = None
        for instruction in decoder.disasm(image.read_bytes(position, end - position), position):
            if instruction.id == 0:
                continue
            decoded.append(instruction)
            target = jump_target(instruction)
            if target is not None:
                targets.add(target)
            table = _table_address(instruction)
            entries = _table_targets(image, table, start, end) if table is not None else []
            if entries:
                tables[instruction.address] = entries
                targets.update(entries)
                restart = table + 4 * len(entries) if table >= instruction.address else instruction.address + instruction.size
                break
        if restart is None:
            break
        following = [target for target in targets if target >= restart]
        if not following:
            break
        position = min(following)
    return FunctionCode(decoded, tables)
