from pipeline.games.rrf import animations
from pipeline.tlc import atlas, png_writer

END = -1
LOOP = -2
SET_COMPOSITE_COUNT = -3
JUMP_TO_LABEL = -5
DEFINE_LABEL = -7
YIELD_TICK = -12
SET_REPEAT_COUNT = -19
REPEAT = -20
SOUND_CUE = -500
LOOP_LABEL = 0


class SheetError(ValueError):
    pass


def event(code, x_value=0, y_value=0):
    return {"x": x_value, "y": y_value, "code": code, "flags": 0}


def single_loop(animation):
    loops = [(index, frame.loop) for index, frame in enumerate(animation.frames) if frame.loop]
    if len(loops) > 1:
        raise SheetError(f"animation has {len(loops)} loops")
    return loops[0] if loops else (None, None)


def frame_events(frame):
    events = [event(SOUND_CUE, sound) for sound in frame.sounds]
    if not frame.placements:
        return events + [event(YIELD_TICK)]
    if len(frame.placements) > 1:
        events.append(event(SET_COMPOSITE_COUNT, len(frame.placements)))
    return events + [event(placement.cel, placement.x, placement.y) for placement in reversed(frame.placements)]


def track(animation):
    loop_index, loop = single_loop(animation)
    events = []
    starts = [None] * len(animation.frames)
    for index, frame in enumerate(animation.frames):
        if loop and index == loop.target_frame:
            if not loop.is_endless():
                events += [event(SET_REPEAT_COUNT, loop.count), event(DEFINE_LABEL, LOOP_LABEL)]
            elif loop.target_frame:
                events.append(event(DEFINE_LABEL, LOOP_LABEL))
        if index == loop_index:
            if loop.is_endless():
                events.append(event(JUMP_TO_LABEL, LOOP_LABEL) if loop.target_frame else event(LOOP))
                return events, starts
            events.append(event(REPEAT))
        starts[index] = len(events)
        events += frame_events(frame)
    events.append(event(END))
    return events, starts


def composed_atlas(cels):
    width, height, positions = atlas.pack([(cel.width, cel.height) for cel in cels])
    planes = [{"width": cel.width, "height": cel.height, "indices": cel.indices, "alpha": cel.alpha()} for cel in cels]
    values, alpha = atlas.compose(width, height, planes, positions)
    regions = [
        {"width": cel.width, "height": cel.height, "atlas_x": position[0], "atlas_y": position[1]}
        for cel, position in zip(cels, positions)
    ]
    return regions, png_writer.encode_la8(width, height, values, alpha)


def document(cel_regions, tracks):
    placed = [item for events in tracks for item in events if item["code"] >= 0]
    return {
        "track_count": len(tracks),
        "cel_count": len(cel_regions),
        "meta": [],
        "uses_absolute_coordinates": any(item["x"] > 0 or item["y"] > 0 for item in placed),
        "tracks": tracks,
        "cels": cel_regions,
    }


def placement_row(animation, frame_index):
    placement = animation.still(frame_index)
    return None if placement is None else [placement.cel, placement.x, placement.y]


def animation_sheet(animation, sound_keys):
    events, starts = track(animation)
    regions, png_bytes = composed_atlas(animation.cels)
    description = document(regions, [events])
    description["frames"] = [
        {"placement": placement_row(animation, index), "event": start} for index, start in enumerate(starts)
    ]
    description["sounds"] = list(sound_keys)
    return description, png_bytes


def pose_frames(animation, first_cel):
    if animation.sounds or any(frame.loop or len(frame.placements) > 1 for frame in animation.frames):
        raise SheetError("pose animation is not a table of frames")
    rows = [placement_row(animation, index) for index in range(len(animation.frames))]
    return [None if row is None else [first_cel + row[0], row[1], row[2]] for row in rows]


def character_sheet(character):
    cels = []
    poses = []
    for pose in character.poses:
        parts = []
        for part_animation in pose.animations:
            if part_animation is None:
                parts.append(None)
                continue
            parts.append(pose_frames(part_animation, len(cels)))
            cels += part_animation.cels
        poses.append({"name": pose.name, "parts": parts})
    regions, png_bytes = composed_atlas(cels)
    description = document(regions, [])
    description["parts"] = [{"name": part.name, "layer": part.layer} for part in character.parts]
    description["poses"] = poses
    return description, png_bytes


def is_backdrop(animation):
    if len(animation.cels) != 1 or len(animation.frames) != 1 or animation.sounds:
        return False
    full_screen = (animation.cels[0].width, animation.cels[0].height) == (640, 480)
    return full_screen and animation.frames[0].placements == (animations.Placement(0, 0, 0),)


def has_holes(picture):
    return picture.transparent_index in picture.indices
