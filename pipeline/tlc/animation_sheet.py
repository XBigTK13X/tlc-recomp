import struct

from pipeline.tlc import cel_rle

HEADER_SIZE = 10
EVENT_SIZE = 8
ANCHOR_SIZE = 4
ANCHOR_SIGN_BIT = 0x800
CEL_HEADER_SIZE = 6


class SheetFormatError(ValueError):
    pass


def parse(blob, anchored=False):
    if len(blob) < HEADER_SIZE:
        raise SheetFormatError("ASEQ blob shorter than its header")
    track_count, cel_count, meta_0, meta_1, meta_2 = struct.unpack_from("<HHHHH", blob, 0)
    offset_table_end = HEADER_SIZE + cel_count * 4
    if offset_table_end > len(blob):
        raise SheetFormatError("cel offset table outside blob")
    cel_offsets = list(struct.unpack_from(f"<{cel_count}I", blob, HEADER_SIZE))
    tracks, data_base = _parse_tracks(blob, offset_table_end, track_count, anchored)
    cels, cels_end = _parse_cels(blob, data_base, cel_offsets)
    for track_index, events in enumerate(tracks):
        for event_index, event in enumerate(events):
            if event["code"] >= cel_count:
                raise SheetFormatError(f"track {track_index} event {event_index} draws missing cel {event['code']}")
    sheet = {
        "track_count": track_count,
        "cel_count": cel_count,
        "meta": [meta_0, meta_1, meta_2],
        "data_base": data_base,
        "tracks": tracks,
        "cels": cels,
        "event_bounds": event_bounds(tracks),
        "uses_absolute_coordinates": uses_absolute_coordinates(tracks),
    }
    if anchored:
        sheet["anchor"] = parse_anchor(blob, offset_table_end)
        sheet["cels_end"] = cels_end
    return sheet


def parse_anchor(blob, offset):
    if offset + ANCHOR_SIZE > len(blob):
        raise SheetFormatError("anchor outside blob")
    x_low, y_low, high_bits, unused = blob[offset : offset + ANCHOR_SIZE]
    if unused:
        raise SheetFormatError(f"anchor has unknown fourth byte {unused}")
    return [_signed_anchor(x_low | (high_bits & 0x0F) << 8), _signed_anchor(y_low | (high_bits & 0xF0) << 4)]


def _signed_anchor(value):
    return ANCHOR_SIGN_BIT - value if value > ANCHOR_SIGN_BIT else value


def _parse_tracks(blob, offset_table_end, track_count, anchored):
    cursor = offset_table_end + track_count * 4
    if cursor > len(blob):
        raise SheetFormatError("track pointer table outside blob")
    placeholder_start = offset_table_end + ANCHOR_SIZE if anchored else offset_table_end
    if any(blob[placeholder_start:cursor]):
        raise SheetFormatError("track pointer placeholders are not zero")
    tracks = []
    for track_index in range(track_count):
        if cursor + 2 > len(blob):
            raise SheetFormatError(f"track {track_index} header outside blob")
        event_count = struct.unpack_from("<H", blob, cursor)[0]
        cursor += 2
        if cursor + event_count * EVENT_SIZE > len(blob):
            raise SheetFormatError(f"track {track_index} events outside blob")
        events = []
        for _ in range(event_count):
            x_value, y_value, code, flags = struct.unpack_from("<hhhH", blob, cursor)
            cursor += EVENT_SIZE
            events.append({"x": x_value, "y": y_value, "code": code, "flags": flags})
        tracks.append(events)
    return tracks, cursor


def _parse_cels(blob, data_base, cel_offsets):
    cels = []
    cels_end = data_base
    for cel_index, relative_offset in enumerate(cel_offsets):
        start = data_base + relative_offset
        if start + CEL_HEADER_SIZE > len(blob):
            raise SheetFormatError(f"cel {cel_index} header outside blob")
        compression_type, width, height = struct.unpack_from("<HHH", blob, start)
        if compression_type not in cel_rle.KNOWN_COMPRESSION_TYPES:
            raise SheetFormatError(f"cel {cel_index} has unknown compression type {compression_type}")
        if width == 0 or height == 0:
            raise SheetFormatError(f"cel {cel_index} has empty size {width}x{height}")
        if cel_index + 1 < len(cel_offsets):
            end = data_base + cel_offsets[cel_index + 1]
        else:
            end = len(blob)
        if end < start + CEL_HEADER_SIZE or end > len(blob):
            raise SheetFormatError(f"cel {cel_index} stream bounds invalid")
        try:
            indices, alpha, consumed = cel_rle.decode(blob[start + CEL_HEADER_SIZE : end], width, height)
        except cel_rle.CelFormatError as error:
            raise SheetFormatError(f"cel {cel_index}: {error}") from error
        cels_end = start + CEL_HEADER_SIZE + consumed
        is_last_cel = cel_index + 1 == len(cel_offsets)
        if not is_last_cel and consumed != end - start - CEL_HEADER_SIZE:
            raise SheetFormatError(f"cel {cel_index} leaves {end - start - CEL_HEADER_SIZE - consumed} unread bytes")
        cels.append(
            {
                "compression_type": compression_type,
                "width": width,
                "height": height,
                "indices": indices,
                "alpha": alpha,
            }
        )
    return cels, cels_end


def event_bounds(tracks):
    cel_events = [event for events in tracks for event in events if event["code"] >= 0]
    if not cel_events:
        return None
    return {
        "min_x": min(event["x"] for event in cel_events),
        "min_y": min(event["y"] for event in cel_events),
        "max_x": max(event["x"] for event in cel_events),
        "max_y": max(event["y"] for event in cel_events),
    }


def uses_absolute_coordinates(tracks):
    for events in tracks:
        first_cel_event = next((event for event in events if event["code"] >= 0), None)
        if first_cel_event is not None and (first_cel_event["x"] > 0 or first_cel_event["y"] > 0):
            return True
    return False


def opcode_histogram(tracks):
    histogram = {}
    for events in tracks:
        for event in events:
            if event["code"] < 0:
                key = event["code"] if event["code"] > -500 else "callback"
                histogram[key] = histogram.get(key, 0) + 1
    return histogram
