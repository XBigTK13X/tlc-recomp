import struct


def decode_tlc_rle(stream, width, height):
    expected_pixels = width * height
    pixels = bytearray()
    pos = 0
    length = len(stream)

    while len(pixels) < expected_pixels and pos < length:
        ctrl = stream[pos]
        pos += 1
        if ctrl == 0x00:
            if pos >= length:
                break
            skip_len = stream[pos]
            pos += 1
            pixels.extend(b"\x00" * skip_len)
        elif ctrl == 0xFF:
            if pos + 1 >= length:
                break
            color = stream[pos]
            run_len = stream[pos + 1]
            pos += 2
            pixels.extend(bytes([color]) * run_len)
        else:
            pixels.extend(stream[pos : pos + ctrl])
            pos += ctrl

    return bytes(pixels[:expected_pixels]), pos


def find_aseq_data_base(blob, num_tracks, offsets):
    cel_count = len(offsets)
    search_start = 10 + (cel_count + num_tracks) * 4
    max_offset = max(offsets) if offsets else 0
    search_limit = len(blob) - max_offset - 6

    for candidate in range(search_start, search_limit + 1):
        valid = True
        for cel_idx, rel_off in enumerate(offsets):
            pos = candidate + rel_off
            if pos + 6 > len(blob):
                valid = False
                break
            comp_type, width, height = struct.unpack("<HHH", blob[pos : pos + 6])
            if (
                comp_type not in (1, 4)
                or not (1 <= width <= 640)
                or not (1 <= height <= 480)
            ):
                valid = False
                break
            next_pos = (
                candidate + offsets[cel_idx + 1]
                if cel_idx + 1 < cel_count
                else len(blob)
            )
            stream = blob[pos + 6 : next_pos]
            if not stream:
                valid = False
                break
            pixels, consumed = decode_tlc_rle(stream, width, height)
            if len(pixels) != width * height:
                valid = False
                break
            if cel_idx + 1 < cel_count and not (0 <= len(stream) - consumed <= 4):
                valid = False
                break
        if valid:
            return candidate
    return None


def parse_aseq_tracks(track_bytes, num_tracks):
    pos = num_tracks * 4
    tracks = []
    for track_idx in range(num_tracks):
        events = []
        while pos + 4 <= len(track_bytes):
            if track_bytes[pos : pos + 4] == b"\xff\xff\x00\x00":
                pos += 4
                break
            if pos + 8 > len(track_bytes):
                pos = len(track_bytes)
                break
            val_a, val_b, val_c, val_d = struct.unpack(
                "<hhHH", track_bytes[pos : pos + 8]
            )
            events.append(
                {
                    "x": val_a,
                    "y": val_b,
                    "cel_or_cmd": val_c,
                    "flags": val_d,
                }
            )
            pos += 8
        tracks.append(
            {
                "track_index": track_idx,
                "events": events,
            }
        )
    return tracks


def parse_aseq_sheet(blob):
    if len(blob) < 10:
        return None

    num_tracks, cel_count, meta_a, meta_b, meta_c = struct.unpack("<HHHHH", blob[:10])
    offset_table_end = 10 + cel_count * 4
    if len(blob) < offset_table_end:
        return None

    offsets = [
        struct.unpack("<I", blob[10 + ii * 4 : 14 + ii * 4])[0]
        for ii in range(cel_count)
    ]
    data_base = find_aseq_data_base(blob, num_tracks, offsets)
    if data_base is None:
        return None

    track_bytes = blob[offset_table_end:data_base]
    tracks = parse_aseq_tracks(track_bytes, num_tracks)

    cels = []
    for cel_idx, rel_off in enumerate(offsets):
        pos = data_base + rel_off
        next_pos = (
            data_base + offsets[cel_idx + 1] if cel_idx + 1 < cel_count else len(blob)
        )
        comp_type, width, height = struct.unpack("<HHH", blob[pos : pos + 6])
        pixels, _ = decode_tlc_rle(blob[pos + 6 : next_pos], width, height)
        cels.append(
            {
                "cel_index": cel_idx,
                "comp_type": comp_type,
                "width": width,
                "height": height,
                "pixels": pixels,
            }
        )

    return {
        "num_tracks": num_tracks,
        "cel_count": cel_count,
        "meta": (meta_a, meta_b, meta_c),
        "data_base": data_base,
        "track_bytes": track_bytes,
        "tracks": tracks,
        "cels": cels,
    }
