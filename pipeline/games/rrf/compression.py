import struct

MAGIC = b"COMP"
FILE_HEADER = struct.Struct("<4sI")
BLOCK_HEADER = struct.Struct("<II")
STREAM_HEADER = struct.Struct("<IH")
STREAM_SIZE_MASK = 0x3FFFFFFF
FIRST_CODE_BIT = 1
PADDING = bytes(16)

LITERAL_SYMBOLS = 286
POSITION_SYMBOLS = 128
FIRST_MATCH_SYMBOL = 256
LONG_MATCH_SYMBOL = 285
MATCH_LENGTH_BASE = 253
POSITION_LOW_BITS = 6
WINDOW_SIZE = POSITION_SYMBOLS << POSITION_LOW_BITS
MAXIMUM_CODE_LENGTH = 16
LENGTH_BITS = 5
LENGTH_MASK = (1 << LENGTH_BITS) - 1
SINGLE_SYMBOL_LENGTHS = [1, 1, 1]
DEFAULT_POSITION_FIRST_LENGTH = 2
DEFAULT_POSITION_STEPS = (1, 1, 3, 6, 13, 31, 78)


class CompressionError(ValueError):
    pass


class BitReader:
    def __init__(self, data, byte_offset):
        self.data = data + PADDING
        self.bit_limit = len(data) * 8
        self.position = byte_offset * 8

    def read(self, bit_count):
        first_byte = self.position >> 3
        window = int.from_bytes(self.data[first_byte : first_byte + 4], "big")
        value = (window >> (32 - (self.position & 7) - bit_count)) & ((1 << bit_count) - 1)
        self.position += bit_count
        if self.position > self.bit_limit:
            raise CompressionError("code tables run past the end of the block")
        return value


def default_position_lengths():
    lengths = []
    length = DEFAULT_POSITION_FIRST_LENGTH
    for symbol in range(POSITION_SYMBOLS):
        length += DEFAULT_POSITION_STEPS.count(symbol)
        lengths.append(length)
    return lengths


def build_lookup(lengths):
    lookup = []
    for length in range(1, MAXIMUM_CODE_LENGTH + 1):
        repeat = 1 << (MAXIMUM_CODE_LENGTH - length)
        for symbol, symbol_length in enumerate(lengths):
            if symbol_length == length:
                lookup.extend([symbol << LENGTH_BITS | length] * repeat)
    if len(lookup) != 1 << MAXIMUM_CODE_LENGTH:
        raise CompressionError("code lengths do not form a complete prefix code")
    return lookup


def single_symbol_lookup(symbol, symbol_count):
    if symbol >= symbol_count:
        raise CompressionError(f"single symbol {symbol} is outside the {symbol_count} symbols")
    return [symbol << LENGTH_BITS] * (1 << MAXIMUM_CODE_LENGTH)


def read_literal_length(reader):
    return reader.read(4) + 1 if reader.read(1) else 0


def read_position_length(reader):
    return reader.read(4)


def read_lookup(reader, symbol_count, symbol_bits, read_length):
    lengths = [read_length(reader) for _index in range(len(SINGLE_SYMBOL_LENGTHS))]
    if lengths == SINGLE_SYMBOL_LENGTHS:
        return single_symbol_lookup(reader.read(symbol_bits), symbol_count)
    lengths.extend(read_length(reader) for _index in range(symbol_count - len(lengths)))
    return build_lookup(lengths)


def read_tables(reader):
    literals = read_lookup(reader, LITERAL_SYMBOLS, LITERAL_SYMBOLS.bit_length(), read_literal_length)
    if reader.read(1):
        return literals, read_lookup(reader, POSITION_SYMBOLS, (POSITION_SYMBOLS - 1).bit_length(), read_position_length)
    return literals, build_lookup(default_position_lengths())


def unpack_block(packed, unpacked_size):
    if len(packed) < STREAM_HEADER.size:
        raise CompressionError(f"{len(packed)} bytes cannot hold a packed block")
    stream_size = STREAM_HEADER.unpack_from(packed)[0] & STREAM_SIZE_MASK
    if stream_size != unpacked_size:
        raise CompressionError(f"packed block holds {stream_size} bytes, its header says {unpacked_size}")
    reader = BitReader(packed, STREAM_HEADER.size)
    reader.position += FIRST_CODE_BIT
    literals, positions = read_tables(reader)
    data = reader.data
    bit_position = reader.position
    bit_limit = reader.bit_limit
    output = bytearray()
    while len(output) < unpacked_size:
        first_byte = bit_position >> 3
        window = int.from_bytes(data[first_byte : first_byte + 8], "big")
        shift = 48 - (bit_position & 7)
        entry = literals[window >> shift & 0xFFFF]
        used = entry & LENGTH_MASK
        symbol = entry >> LENGTH_BITS
        if symbol < FIRST_MATCH_SYMBOL:
            output.append(symbol)
            bit_position += used
        else:
            if symbol == LONG_MATCH_SYMBOL:
                used += 8
                symbol += window >> (shift + 16 - used) & 0xFF
            entry = positions[window >> (shift - used) & 0xFFFF]
            used += (entry & LENGTH_MASK) + POSITION_LOW_BITS
            low_bits = window >> (shift + 16 - used) & ((1 << POSITION_LOW_BITS) - 1)
            distance = ((entry >> LENGTH_BITS) << POSITION_LOW_BITS | low_bits) + 1
            bit_position += used
            length = symbol - MATCH_LENGTH_BASE
            start = len(output) - distance
            if start < 0:
                raise CompressionError(f"match reaches {-start} bytes before the start of the block")
            if distance >= length:
                output += output[start : start + length]
            else:
                output += (output[start:] * (length // distance + 1))[:length]
        if bit_position > bit_limit:
            raise CompressionError(f"packed data ends after {len(output)} of {unpacked_size} bytes")
    if len(output) != unpacked_size:
        raise CompressionError(f"block unpacks to {len(output)} bytes, expected {unpacked_size}")
    return bytes(output)


def unpack(payload):
    if len(payload) < FILE_HEADER.size or not payload.startswith(MAGIC):
        raise CompressionError("payload has no COMP header")
    total_size = FILE_HEADER.unpack_from(payload)[1]
    position = FILE_HEADER.size
    blocks = []
    unpacked_total = 0
    while unpacked_total < total_size:
        if position + BLOCK_HEADER.size > len(payload):
            raise CompressionError(f"payload ends after {unpacked_total} of {total_size} bytes")
        unpacked_size, packed_size = BLOCK_HEADER.unpack_from(payload, position)
        position += BLOCK_HEADER.size
        packed = payload[position : position + packed_size]
        if len(packed) != packed_size:
            raise CompressionError(f"block needs {packed_size} bytes, {len(packed)} are left")
        if unpacked_size == 0:
            raise CompressionError("empty block")
        blocks.append(packed if unpacked_size == packed_size else unpack_block(packed, unpacked_size))
        position += packed_size
        unpacked_total += unpacked_size
    if unpacked_total != total_size:
        raise CompressionError(f"blocks hold {unpacked_total} bytes, expected {total_size}")
    if position != len(payload):
        raise CompressionError(f"{len(payload) - position} bytes follow the last block")
    return b"".join(blocks)
