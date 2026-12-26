extends RefCounted

const HOME = 5
const BELOW = 1
const ABOVE = 9
const PREVIOUS = 4
const NEXT = 6
const STEP_PIXELS = 10

static func rect(left: int, top: int, right: int, bottom: int) -> Rect2i:
	return Rect2i(left, top, right - left, bottom - top)

static func region(number: int, left: int, top: int, right: int, bottom: int) -> Dictionary:
	return {"number": number, "rectangle": rect(left, top, right, bottom)}

static func prop(number: int, left: int, top: int, right: int, bottom: int, row: int = 0) -> Dictionary:
	return {"row": row, "number": number, "corner": Vector2i(left, top), "rectangle": rect(left, top, right, bottom)}

static func cel(offset_x: int, offset_y: int = 0, cel_index: int = 0) -> Dictionary:
	return {"cel": cel_index, "x": offset_x, "y": offset_y}

static func code(value: int, first: int = 0, second: int = 0) -> Dictionary:
	return {"cel": value, "x": first, "y": second}

static func finish() -> Dictionary:
	return code(-1)

static func track(events: Array) -> Dictionary:
	var all_events = [cel(0), cel(0)]
	all_events.append_array(events)
	return {"events": all_events, "sizes": [Vector2i(84, 161), Vector2i(60, 161)]}

static func walk_track() -> Dictionary:
	var events = []
	for index in 4:
		events.append(cel(STEP_PIXELS * (index + 1)))
	events.append(code(-507, 2))
	return track(events)

static func plain_track() -> Dictionary:
	return track([cel(0), cel(0), finish()])

static func default_tracks() -> Dictionary:
	var tracks = {}
	var constants = (RrsAssets as Script).get_script_constant_map()
	for name in constants:
		if str(name).begins_with("SAM_SKILLWAY_"):
			tracks[constants[name]] = plain_track()
	for name in constants:
		if str(name).begins_with("SKILLWAY_PROP_") and typeof(constants[name]) == TYPE_INT:
			tracks[constants[name]] = plain_track()
	tracks[RrsAssets.SAM_SKILLWAY_WALK] = walk_track()
	return tracks

static func make(regions: Array, props: Array = [], extra: Dictionary = {}, overrides: Dictionary = {}) -> RrsSkillwayMovement:
	var pictures = {}
	for number in [BELOW, PREVIOUS, NEXT, ABOVE]:
		pictures[number] = {"regions": [], "props": []}
	pictures[HOME] = {"regions": regions, "props": props}
	for number in extra:
		pictures[number] = extra[number]
	var tracks = default_tracks()
	for sheet in overrides:
		tracks[sheet] = overrides[sheet]
	return RrsSkillwayMovement.new(tracks, pictures)

static func begin(movement: RrsSkillwayMovement, left_edge: int = 100, top: int = 300, faces_left: bool = false, level: int = 0, tall: bool = false) -> void:
	movement.start(HOME, Vector2i(left_edge, top), faces_left, level, tall)
	tick(movement)

static func no_tile(rectangle: Rect2i) -> bool:
	return false

static func any_tile(rectangle: Rect2i) -> bool:
	return true

static func tick(movement: RrsSkillwayMovement, count: int = 1) -> void:
	for index in count:
		movement.step(no_tile)

static func hold(movement: RrsSkillwayMovement, keys: String) -> void:
	movement.set_held(keys.contains("l"), keys.contains("r"), keys.contains("u"), keys.contains("d"))

static func sounds(movement: RrsSkillwayMovement) -> Array:
	var heard = []
	movement.sound.connect(func(name): heard.append(name))
	return heard

static func counter(movement_signal: Signal) -> Array:
	var calls = []
	movement_signal.connect(func(): calls.append(1))
	return calls
