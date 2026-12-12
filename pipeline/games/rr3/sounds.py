import struct

from pipeline.tlc import sound

FORMAT_CHUNK_SIZE = 16
WAVE_FORMATS = ((22050, 8), (11025, 8), (22050, 16))
CHANNELS = 1
MIDI_HEADER_SIZE = 6
MIDI_FORMATS = (0, 1)
MIDI_DEFAULT_TEMPO = 500000
MIDI_REMNANT = b"\x2f\x00"
META_END_OF_TRACK = 0x2F
META_TEMPO = 0x51
STATUS_META = 0xFF
STATUS_SYSEX = (0xF0, 0xF7)
ONE_BYTE_EVENTS = (0xC0, 0xD0)


class SoundFormatError(sound.SoundFormatError):
    pass


def read_chunk(blob, position, end):
    if position + 8 > end:
        raise SoundFormatError("chunk header is cut off")
    chunk_id, size = struct.unpack_from("<4sI", blob, position)
    if position + 8 + size > end:
        raise SoundFormatError(f"chunk {chunk_id!r} runs past its parent")
    return chunk_id, blob[position + 8 : position + 8 + size], position + 8 + size


def parse_format(payload):
    if len(payload) != FORMAT_CHUNK_SIZE:
        raise SoundFormatError(f"fmt chunk has {len(payload)} bytes")
    format_tag, channels, rate, byte_rate, block_align, bits = struct.unpack("<HHIIHH", payload)
    if format_tag != sound.PCM_FORMAT or channels != CHANNELS or (rate, bits) not in WAVE_FORMATS:
        raise SoundFormatError(f"unknown format: tag {format_tag}, {channels} channels, {rate} Hz, {bits} bit")
    if block_align != channels * bits // 8 or byte_rate != rate * block_align:
        raise SoundFormatError("inconsistent fmt chunk")
    return {"channels": channels, "rate": rate, "bits": bits}


def parse_clip_name(payload):
    chunk_id, value, position = read_chunk(payload, 0, len(payload))
    if chunk_id != b"INAM":
        raise SoundFormatError(f"unknown INFO entry {chunk_id!r}")
    if len(payload) != position + (position & 1):
        raise SoundFormatError("INFO chunk has more than the clip name")
    if not value.endswith(b"\0") or value.index(b"\0") != len(value) - 1:
        raise SoundFormatError("clip name is not one NUL-terminated string")
    return value[:-1].decode("ascii")


def parse_wavx(blob):
    blob = bytes(blob)
    if len(blob) < 12 or blob[:4] != b"RIFF" or blob[8:12] != b"WAVE":
        raise SoundFormatError("not a RIFF/WAVE blob")
    riff_end = 8 + struct.unpack_from("<I", blob, 4)[0]
    if riff_end > len(blob):
        raise SoundFormatError("RIFF size exceeds the blob")
    chunk_id, payload, position = read_chunk(blob, 12, riff_end)
    if chunk_id != b"fmt ":
        raise SoundFormatError(f"expected fmt chunk, found {chunk_id!r}")
    parsed = parse_format(payload)
    chunk_id, payload, position = read_chunk(blob, position, riff_end)
    parsed["name"] = None
    if chunk_id == b"INFO":
        parsed["name"] = parse_clip_name(payload)
        chunk_id, payload, position = read_chunk(blob, position, riff_end)
    if chunk_id != b"data":
        raise SoundFormatError(f"expected data chunk, found {chunk_id!r}")
    if len(payload) % (parsed["bits"] // 8):
        raise SoundFormatError("data length is not a whole number of frames")
    padded_end = position + (len(payload) & 1)
    if riff_end not in (position, padded_end):
        raise SoundFormatError("RIFF size does not end at the data chunk")
    if any(blob[position:]):
        raise SoundFormatError("bytes after the data chunk are not zero padding")
    parsed["pcm"] = payload
    return parsed


def to_wav(parsed):
    block_align = parsed["channels"] * parsed["bits"] // 8
    format_chunk = struct.pack(
        "<HHIIHH",
        sound.PCM_FORMAT,
        parsed["channels"],
        parsed["rate"],
        parsed["rate"] * block_align,
        block_align,
        parsed["bits"],
    )
    pcm = parsed["pcm"]
    body = b"WAVEfmt " + struct.pack("<I", len(format_chunk)) + format_chunk
    body += b"data" + struct.pack("<I", len(pcm)) + pcm + bytes(len(pcm) & 1)
    return b"RIFF" + struct.pack("<I", len(body)) + body


def parse_bank(blob, directory):
    if len(blob) < 2:
        raise SoundFormatError("sound bank has no count")
    count = struct.unpack_from("<H", blob)[0]
    end = 2 + count * 2
    if count == 0 or end > len(blob):
        raise SoundFormatError(f"sound bank count {count} does not fit {len(blob)} bytes")
    if any(blob[end:]):
        raise SoundFormatError("sound bank padding is not zero")
    sound_ids = list(struct.unpack_from(f"<{count}H", blob, 2))
    missing = [sound_id for sound_id in sound_ids if ("WAVX", sound_id) not in directory]
    if missing:
        raise SoundFormatError(f"sound bank ids without a WAVX: {missing}")
    return sound_ids


def read_byte(data, position):
    if position >= len(data):
        raise SoundFormatError("MIDI track is cut off")
    return data[position], position + 1


def read_variable(data, position):
    value = 0
    for _ in range(4):
        byte, position = read_byte(data, position)
        value = (value << 7) | (byte & 0x7F)
        if not byte & 0x80:
            return value, position
    raise SoundFormatError("MIDI variable length quantity is too long")


def walk_track(track):
    position = 0
    tick = 0
    running_status = None
    tempos = []
    while position < len(track):
        delta, position = read_variable(track, position)
        tick += delta
        status, position = read_byte(track, position)
        if status == STATUS_META:
            running_status = None
            meta_type, position = read_byte(track, position)
            length, position = read_variable(track, position)
            payload = track[position : position + length]
            position += length
            if meta_type == META_END_OF_TRACK:
                if length or position != len(track):
                    raise SoundFormatError("end of track is not the last event")
                return tick, tempos
            if meta_type == META_TEMPO:
                if len(payload) != 3:
                    raise SoundFormatError("tempo event is not 3 bytes")
                tempos.append((tick, int.from_bytes(payload, "big")))
        elif status in STATUS_SYSEX:
            running_status = None
            length, position = read_variable(track, position)
            position += length
        else:
            if status & 0x80:
                if status >= 0xF0:
                    raise SoundFormatError(f"unexpected MIDI status {status:#x}")
                running_status = status
            elif running_status is None:
                raise SoundFormatError("MIDI data byte without a running status")
            else:
                position -= 1
            data_count = 1 if running_status & 0xF0 in ONE_BYTE_EVENTS else 2
            for _ in range(data_count):
                value, position = read_byte(track, position)
                if value & 0x80:
                    raise SoundFormatError("MIDI status byte inside an event")
    raise SoundFormatError("MIDI track has no end of track")


def ticks_to_seconds(length_ticks, tempos, division):
    microseconds = 0
    last_tick = 0
    tempo = MIDI_DEFAULT_TEMPO
    for tick, next_tempo in sorted(tempos, key=lambda change: change[0]):
        if tick >= length_ticks:
            break
        microseconds += (tick - last_tick) * tempo
        last_tick = tick
        tempo = next_tempo
    microseconds += (length_ticks - last_tick) * tempo
    return microseconds / division / 1000000


def parse_midi(data):
    data = bytes(data)
    if len(data) < 14 or data[:4] != b"MThd":
        raise SoundFormatError("not a standard MIDI file")
    header_size, midi_format, track_count, division = struct.unpack_from(">IHHH", data, 4)
    if header_size != MIDI_HEADER_SIZE or midi_format not in MIDI_FORMATS:
        raise SoundFormatError(f"unknown MIDI header: size {header_size}, format {midi_format}")
    if track_count == 0 or (midi_format == 0 and track_count != 1):
        raise SoundFormatError(f"MIDI format {midi_format} with {track_count} tracks")
    if division == 0 or division & 0x8000:
        raise SoundFormatError("MIDI division is not ticks per quarter note")
    position = 8 + header_size
    length_ticks = 0
    tempos = []
    for _ in range(track_count):
        if position + 8 > len(data) or data[position : position + 4] != b"MTrk":
            raise SoundFormatError("MIDI track chunk is missing")
        size = struct.unpack_from(">I", data, position + 4)[0]
        position += 8
        if position + size > len(data):
            raise SoundFormatError("MIDI track runs past the file")
        track_ticks, track_tempos = walk_track(data[position : position + size])
        position += size
        length_ticks = max(length_ticks, track_ticks)
        tempos += track_tempos
    if data[position:] not in (b"", MIDI_REMNANT):
        raise SoundFormatError("unknown bytes after the last MIDI track")
    return {
        "format": midi_format,
        "track_count": track_count,
        "division": division,
        "length_ticks": length_ticks,
        "length_seconds": ticks_to_seconds(length_ticks, tempos, division),
    }
