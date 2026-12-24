from pipeline.tlc import animation_sheet
from pipeline.tlc.animation_sheet import SheetFormatError

STAGE_SIZE = (640, 480)
UNREAD_HEADER_WORDS = [15, 1]
CEL_COMPRESSION_TYPE = 4

END = -1
LOOP = -2
HOLD = -4
SAM_STEP_OVER = -5
SAM_CONTINUE_AT = -7
SPECIAL = -500
RETAIL_COMMANDS = (END, LOOP, HOLD, SAM_STEP_OVER, SAM_CONTINUE_AT, SPECIAL)

SAM_STEP_OVER_CALLBACK = -505
SAM_CONTINUE_AT_CALLBACK = -507
CONVERTED_COMMANDS = {
    SAM_STEP_OVER: SAM_STEP_OVER_CALLBACK,
    SAM_CONTINUE_AT: SAM_CONTINUE_AT_CALLBACK,
}


def parse(blob):
    sheet = animation_sheet.parse(blob, anchored=True)
    frames_per_second = _frame_rate(sheet["meta"])
    if sheet["track_count"] != 1:
        raise SheetFormatError(f"sequence has {sheet['track_count']} tracks instead of one")
    _check_cels(sheet["cels"])
    _check_tail(blob, sheet)
    _check_track(sheet["tracks"][0])
    return {
        **sheet,
        "tracks": [[_converted_event(event) for event in sheet["tracks"][0]]],
        "frames_per_second": frames_per_second,
        "frame_milliseconds": 1000 // frames_per_second,
    }


def is_background(sheet):
    return sheet["cel_count"] == 1 and (sheet["cels"][0]["width"], sheet["cels"][0]["height"]) == STAGE_SIZE


def background(sheet):
    if not is_background(sheet):
        raise SheetFormatError("sequence is not one full-stage cel")
    cel = sheet["cels"][0]
    if not all(cel["alpha"]):
        raise SheetFormatError("background has transparent pixels")
    return {"width": cel["width"], "height": cel["height"], "indices": cel["indices"]}


def _frame_rate(meta):
    if meta[1:] != UNREAD_HEADER_WORDS:
        raise SheetFormatError(f"unknown header words {meta[1:]}")
    frames_per_second = meta[0] & 0xFF
    if meta[0] >> 8:
        raise SheetFormatError("big-endian sequences are not supported")
    if not 0 < frames_per_second < 0x80:
        raise SheetFormatError(f"invalid frame rate {frames_per_second}")
    return frames_per_second


def _check_cels(cels):
    for cel_index, cel in enumerate(cels):
        if cel["compression_type"] != CEL_COMPRESSION_TYPE:
            raise SheetFormatError(f"cel {cel_index} has unknown compression type {cel['compression_type']}")


def _check_tail(blob, sheet):
    if any(blob[sheet["cels_end"] :]):
        raise SheetFormatError("nonzero bytes after the last cel")


def _check_track(events):
    codes = [event["code"] for event in events]
    unknown = sorted({code for code in codes if code < 0} - set(RETAIL_COMMANDS))
    if unknown:
        raise SheetFormatError(f"unknown sequence command {unknown[0]}")
    if codes.count(END) != 1 or codes[-1] != END:
        raise SheetFormatError("track does not end in its only end command")
    if all(code < 0 for code in codes):
        raise SheetFormatError("track draws no cel")
    for event_index, event in enumerate(events):
        if event["code"] == SAM_CONTINUE_AT and not 0 <= event["x"] < len(events):
            raise SheetFormatError(f"event {event_index} continues at missing event {event['x']}")


def _converted_event(event):
    if event["code"] >= 0:
        return {**event, "flags": 0}
    return {**event, "code": CONVERTED_COMMANDS.get(event["code"], event["code"])}
