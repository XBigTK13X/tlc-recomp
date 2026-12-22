import math

RANGE = "range"
ARGUMENT = "argument"
GLOBAL = "global"
TABLE = "table"
LOCAL = "local"
ALTERNATIVE_LIMIT = 24
UNKNOWN_ATOM = (RANGE, 0, 1, None)
UNKNOWN = frozenset((UNKNOWN_ATOM,))


def signed(number):
    number &= 0xFFFFFFFF
    return number - 0x100000000 if number & 0x80000000 else number


def constant(number):
    return frozenset(((RANGE, signed(number), 0, 1),))


def counted(start, stride, count):
    return constant(start) if count == 1 else frozenset(((RANGE, start, stride, count),))


def argument(index):
    return frozenset(((ARGUMENT, index, 0),))


def global_value(address):
    return frozenset(((GLOBAL, address, 0),))


def local_address(displacement):
    return frozenset(((LOCAL, displacement),))


def table_value(address, stride, count):
    return frozenset(((TABLE, address, stride, count, 0),))


def constant_of(value):
    if len(value) != 1:
        return None
    atom = next(iter(value))
    return atom[1] if atom[0] == RANGE and atom[3] == 1 else None


def local_of(value):
    if len(value) != 1:
        return None
    atom = next(iter(value))
    return atom[1] if atom[0] == LOCAL else None


def join(first, second):
    united = first | second
    return united if len(united) <= ALTERNATIVE_LIMIT else UNKNOWN


def _shift_atom(atom, amount):
    if atom[0] == RANGE:
        return (RANGE, atom[1] + amount) + atom[2:]
    if atom[0] == LOCAL:
        return (LOCAL, atom[1] + amount)
    return atom[:-1] + (atom[-1] + amount,)


def shift(value, amount):
    return frozenset(_shift_atom(atom, amount) for atom in value)


def scale(value, factor):
    if factor == 1:
        return value
    result = set()
    for atom in value:
        if atom[0] == RANGE:
            result.add((RANGE, atom[1] * factor, atom[2] * factor, atom[3]))
        else:
            result.add((RANGE, 0, factor, None))
    return frozenset(result)


def _add_atoms(first, second):
    if first[0] == RANGE and first[3] == 1:
        return _shift_atom(second, first[1])
    if second[0] == RANGE and second[3] == 1:
        return _shift_atom(first, second[1])
    start = 0
    stride = 0
    for atom in (first, second):
        if atom[0] == RANGE:
            start += atom[1]
            stride = math.gcd(stride, atom[2])
        else:
            stride = 1
    return (RANGE, start, stride, None)


def add(first, second):
    if len(first) * len(second) > ALTERNATIVE_LIMIT:
        return UNKNOWN
    return frozenset(_add_atoms(left, right) for left in first for right in second)


def substitute(value, arguments):
    result = set()
    for atom in value:
        if atom[0] != ARGUMENT:
            result.add(atom)
        elif atom[1] < len(arguments):
            result |= shift(arguments[atom[1]], atom[2])
        else:
            result.add((RANGE, atom[2], 1, None))
    return frozenset(result)


def has_argument(value):
    return any(atom[0] == ARGUMENT for atom in value)
