from pipeline.games.rr3 import graphics, sequences
from pipeline.tlc import animation_sheet, resource_export

KEY_INDEX = 1
CODE_END = -1
CODE_LOOP = -2
CODE_SET_COMPOSITE_COUNT = -3
CODE_JUMP_TO_LABEL = -5
CODE_DEFINE_LABEL = -7
CODE_YIELD_TICK = -12
CODE_SET_REPEAT_COUNT = -19
CODE_REPEAT = -20
CODE_DEFINE_SECOND_LABEL = -22
CODE_SET_SECOND_REPEAT_COUNT = -23
CODE_REPEAT_SECOND = -24
CODE_SOUND_START = -500
CODE_SOUND_STOP = -501
REPEAT_CODES = (
    (CODE_SET_REPEAT_COUNT, CODE_DEFINE_LABEL, CODE_REPEAT),
    (CODE_SET_SECOND_REPEAT_COUNT, CODE_DEFINE_SECOND_LABEL, CODE_REPEAT_SECOND),
)
PERSISTENT_CEL_FLAGS = 6
KEPT_CEL_FLAG = 4
DELTA_MOVIES = (
    "RR300:5",
    "RR303:3075",
    "RR303:3078",
    "RR303:3081",
    "RR304:4099",
    "RR304:4102",
    "RR305:5123",
    "RR305:5126",
)
CEL_DONORS = {
    "RR300:79": "RR300:80",
    "RR300:81": "RR300:82",
    "RR301:1177": "RR301:1176",
    "RR301:1188": "RR301:1187",
    "RR302:2162": "RR302:2163",
    "RR302:2164": "RR302:2165",
    "RR302:2167": "RR302:2168",
    "RR302:2169": "RR302:2170",
    "RR302:2173": "RR302:2174",
    "RR306:6147": "RR306:6148",
}


class ConversionError(ValueError):
    pass


def event(code, x_value=0, y_value=0, flags=0):
    return {"x": x_value, "y": y_value, "code": code, "flags": flags}


def keyed_alpha(indices, covered):
    return bytes(255 if is_covered and index != KEY_INDEX else 0 for index, is_covered in zip(indices, covered))


def cel_document(width, height, indices, alpha, packed):
    if width == 0 or height == 0:
        return {"width": 1, "height": 1, "indices": b"\0", "alpha": b"\0", "compression_type": 0}
    return {"width": width, "height": height, "indices": indices, "alpha": alpha, "compression_type": int(packed)}


def blank_cel():
    return cel_document(0, 0, b"", b"", False)


def mirrored_cel(cel):
    width = cel["width"]
    mirrored = dict(cel)
    for plane in ("indices", "alpha"):
        mirrored[plane] = b"".join(cel[plane][start : start + width][::-1] for start in range(0, len(cel[plane]), width))
    return mirrored


class CelTable:
    def __init__(self, cels, scripts):
        self.cels = cels
        self.own_count = len(cels)
        referenced = [
            operands[2]
            for script in scripts
            for opcode, operands in script.ops
            if opcode == sequences.OP_PLACE_CEL
        ]
        self.mirror_base = max([self.own_count] + [index + 1 for index in referenced])
        self.mirrors = {}

    def index_of(self, cel_index, flags):
        if not flags & sequences.PLACE_FLAG_MIRROR or cel_index >= self.own_count:
            return cel_index
        if cel_index not in self.mirrors:
            while len(self.cels) < self.mirror_base:
                self.cels.append(blank_cel())
            self.mirrors[cel_index] = len(self.cels)
            self.cels.append(mirrored_cel(self.cels[cel_index]))
        return self.mirrors[cel_index]

    def padded(self):
        while len(self.cels) < self.mirror_base:
            self.cels.append(blank_cel())
        return self.cels


def _frame_events(sounds, places, ticks):
    events = list(sounds)
    if places:
        events.append((places[0][0], event(CODE_SET_COMPOSITE_COUNT, len(places))))
        events.extend(places)
    elif ticks:
        events.append((None, event(CODE_YIELD_TICK)))
    return events


def _insert_repeat(track, target_word, count_field, repeat_bias):
    target = target_word - repeat_bias
    slot = 1 if count_field & sequences.REPEAT_SLOT_FLAG else 0
    count = count_field & sequences.REPEAT_COUNT_MASK
    position = next((ii for ii, (word, _) in enumerate(track) if word is not None and word >= target), len(track))
    set_count, define_label, repeat = REPEAT_CODES[slot]
    if count:
        opening = [(None, event(set_count, count)), (None, event(define_label))]
        closing = event(repeat)
    elif target == 0:
        opening = []
        closing = event(CODE_LOOP)
    elif slot == 0:
        opening = [(None, event(CODE_DEFINE_LABEL))]
        closing = event(CODE_JUMP_TO_LABEL)
    else:
        raise ConversionError("an endless repeat uses the second counter slot")
    track[position:position] = opening
    track.append((None, closing))


def convert_script(script, cel_table):
    track = []
    sounds = []
    places = []
    word = 0
    for opcode, operands in script.ops:
        if opcode == sequences.OP_PLACE_CEL:
            x_value, y_value, cel_index, flags = operands
            places.append((word, event(cel_table.index_of(cel_index, flags), x_value, y_value, flags)))
        elif opcode == sequences.OP_SOUND_START:
            sounds.append((word, event(CODE_SOUND_START, operands[0], operands[1])))
        elif opcode == sequences.OP_SOUND_STOP:
            sounds.append((word, event(CODE_SOUND_STOP, operands[0])))
        elif opcode == sequences.OP_FRAME_END:
            track.extend(_frame_events(sounds, places, True))
            sounds = []
            places = []
        elif opcode == sequences.OP_REPEAT:
            if places:
                raise ConversionError("a repeat follows cel placements inside one frame")
            track.extend(sounds)
            sounds = []
            _insert_repeat(track, operands[0], operands[1], script.repeat_bias)
        elif opcode == sequences.OP_SCRIPT_END:
            track.extend(_frame_events(sounds, places, False))
            track.append((None, event(CODE_END)))
        else:
            raise ConversionError(f"script op {opcode:#06x} has no sheet event")
        word += 1 + sequences.OPERAND_COUNTS[opcode]
    return [item for _, item in track]


def _sheet(tracks, cels, own_count):
    return {
        "track_count": len(tracks),
        "cel_count": len(cels),
        "meta": [own_count],
        "tracks": tracks,
        "cels": cels,
        "event_bounds": animation_sheet.event_bounds(tracks),
        "uses_absolute_coordinates": animation_sheet.uses_absolute_coordinates(tracks),
    }


def delta_script(script):
    ops = []
    for opcode, operands in script.ops:
        if opcode == sequences.OP_PLACE_CEL:
            x_value, y_value, cel_index, flags = operands
            if cel_index < 1:
                raise ConversionError("a delta movie counts its cels from 1")
            operands = (x_value, y_value, cel_index - 1, flags | KEPT_CEL_FLAG)
        ops.append((opcode, operands))
    return sequences.Script(script.tag, ops, script.end_offset, script.repeat_bias)


def require_paired_cels(key, sheet):
    own_count = sheet["meta"][0]
    foreign = [
        item["code"]
        for track in sheet["tracks"]
        for item in track
        if item["code"] >= own_count and sheet["cels"][item["code"]]["width"] * sheet["cels"][item["code"]]["height"] == 1
    ]
    if own_count and foreign:
        raise ConversionError(f"{key} names cels {sorted(set(foreign))} of another file and has no donor")


def from_sequence_blob(blob, donor_blob=None, is_delta_movie=False):
    if sequences.is_bare_script(blob):
        scripts = [sequences.parse_bare_script(blob)]
        parsed_cels = []
    else:
        records = sequences.parse_sequence(blob).records
        scripts = [record.payload for record in records if record.kind == "script"]
        parsed_cels = [record.payload for record in records if record.kind == "cel"]
    if donor_blob is not None:
        donor_records = sequences.parse_sequence(donor_blob).records
        parsed_cels += [record.payload for record in donor_records if record.kind == "cel"]
    cels = [
        cel_document(cel.width, cel.height, cel.indices, keyed_alpha(cel.indices, cel.covered), cel.packed)
        for cel in parsed_cels
    ]
    if is_delta_movie:
        scripts = [delta_script(script) for script in scripts]
    own_count = len(cels)
    cel_table = CelTable(cels, scripts)
    tracks = [convert_script(script, cel_table) for script in scripts]
    return _sheet(tracks, cel_table.padded() if scripts else cels, own_count)


def from_still(image):
    cel = cel_document(image.width, image.height, image.indices, keyed_alpha(image.indices, image.covered), image.packed)
    return _sheet([[event(0), event(CODE_END)]], [cel], 1)


def parse_graphic(blob):
    if not graphics.is_still(blob):
        return "sheet", from_sequence_blob(blob)
    image = graphics.parse_image(blob)
    if (image.width, image.height) == (512, 384):
        return "background", {"width": image.width, "height": image.height, "indices": image.indices}
    return "sheet", from_still(image)


def entries(sheet):
    document, png_bytes = resource_export.sheet_entries(sheet)
    document["persistent_cel_flags"] = PERSISTENT_CEL_FLAGS
    return document, png_bytes
