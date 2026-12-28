import struct

PCM_FORMAT = 1


class SoundFormatError(ValueError):
    pass


def riff_bytes(blob):
    if len(blob) < 12 or blob[:4] != b"RIFF" or blob[8:12] != b"WAVE":
        raise SoundFormatError("not a RIFF/WAVE blob")
    riff_size = struct.unpack_from("<I", blob, 4)[0]
    if 8 + riff_size > len(blob):
        raise SoundFormatError(f"RIFF size {riff_size} exceeds blob length {len(blob)}")
    return bytes(blob[: 8 + riff_size])


def inspect(blob):
    info = parse(blob)
    del info["pcm"]
    return info


def parse(blob):
    riff = riff_bytes(blob)
    cursor = 12
    format_fields = None
    data_length = None
    data_start = None
    chunk_ids = []
    while cursor + 8 <= len(riff):
        chunk_id = riff[cursor : cursor + 4]
        chunk_length = struct.unpack_from("<I", riff, cursor + 4)[0]
        payload_start = cursor + 8
        if payload_start + chunk_length > len(riff):
            raise SoundFormatError(f"chunk {chunk_id!r} runs past the RIFF end")
        chunk_ids.append(chunk_id.decode("ascii"))
        if chunk_id == b"fmt ":
            format_fields = struct.unpack_from("<HHIIHH", riff, payload_start)
        elif chunk_id == b"data":
            data_length = chunk_length
            data_start = payload_start
        cursor = payload_start + chunk_length + (chunk_length & 1)
    if format_fields is None or data_length is None:
        raise SoundFormatError(f"missing fmt or data chunk, found {chunk_ids}")
    format_tag, channels, rate, byte_rate, block_align, bits = format_fields
    if format_tag != PCM_FORMAT:
        raise SoundFormatError(f"format tag {format_tag} is not PCM")
    if block_align != channels * bits // 8 or byte_rate != rate * block_align:
        raise SoundFormatError("inconsistent fmt chunk")
    if data_length % block_align:
        raise SoundFormatError("data length is not a whole number of frames")
    frame_count = data_length // block_align
    return {
        "channels": channels,
        "rate": rate,
        "bits": bits,
        "frame_count": frame_count,
        "duration_ms": round(frame_count * 1000 / rate),
        "chunks": chunk_ids,
        "pcm": riff[data_start : data_start + data_length],
    }


def decode_text(blob):
    return bytes(blob).split(b"\x00", 1)[0].decode("latin-1")


def format_key(info):
    return f"{info['rate']}Hz_{info['bits']}bit_{info['channels']}ch"
