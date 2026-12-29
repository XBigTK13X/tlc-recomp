class_name RrsSkillwayMovement
extends RefCounted

signal picture_changed(picture: int)
signal reached(rectangle: Rect2i, event_y: int, faces_left: bool, reaches_right: bool)
signal walked_left
signal walked_right
signal pressed_up
signal reach_started
signal fell
signal sound(name: String)
signal left_room

enum Mode { GROUND, PIT_LEAP, CLIMB, BARS, RIDE }
enum Kind { NONE, ROPE, WIDE_ROPE, POLE }

const START_GROUND = 300
const LEVEL_HEIGHT = 58
const PAUSE_SIDE = 12
const PAUSE_LONG = 24
const SCREEN_WIDTH = 640
const MAX_LEVEL = 2
const SLIDE_START = Vector2i(237, 136)
const HANG_OFFSET_LEFT = 36
const HANG_OFFSET_RIGHT = 54
const JUMP_LAND_AHEAD = 20
const JUMP_MISS_AHEAD = 30
const MISS_SKIP = 4
const HEIGHT_TOLERANCE = 12

var tracks: Dictionary
var pictures: Dictionary
var picture = 0
var level = 0
var ground = START_GROUND
var mode = Mode.GROUND
var kind = Kind.NONE
var hand = 0
var tall_steps = false
var figure: RrsSkillwayFigure
var regions: RrsSkillwayRegions
var props: RrsSkillwayProps
var edges: RrsSkillwayEdges
var climbing: RrsSkillwayClimbing
var bars: RrsSkillwayBars
var falls: RrsSkillwayFalls
var held_left = false
var held_right = false
var held_up = false
var held_down = false
var space_remembered = false
var reaching = false
var reach_counts = false
var reach_right = false
var pause_steps = 0
var is_locked = false
var pending = ""
var walking = false
var inside = false
var due_picture = 0
var way_out = 0
var tubes_armed = true
var has_left = false
var ride_sheet = 0
var drop_ground = false
var tile_near: Callable
var is_moving_to_exit: bool:
	get:
		return way_out != 0 and not has_left

func _init(track_data: Dictionary, picture_data: Dictionary) -> void:
	tracks = track_data
	pictures = picture_data
	figure = RrsSkillwayFigure.new(tracks)
	figure.command_handler = _on_command
	figure.handoff_handler = _on_handoff
	edges = RrsSkillwayEdges.new(self)
	climbing = RrsSkillwayClimbing.new(self)
	bars = RrsSkillwayBars.new(self)
	falls = RrsSkillwayFalls.new(self)
	regions = RrsSkillwayRegions.new()
	props = RrsSkillwayProps.new(tracks)

func start(first_picture: int, corner: Vector2i, faces_left: bool, first_level: int, tall: bool) -> void:
	tall_steps = tall
	level = first_level
	ground = START_GROUND
	mode = Mode.GROUND
	kind = Kind.NONE
	pause_steps = 0
	is_locked = false
	pending = ""
	walking = false
	has_left = false
	way_out = 0
	reaching = false
	space_remembered = false
	build_picture(first_picture)
	figure.stand_at(corner, faces_left)

func release() -> void:
	edges = null
	climbing = null
	bars = null
	falls = null
	tile_near = Callable()

func set_held(left: bool, right: bool, up: bool, down: bool) -> void:
	held_left = left and not right
	held_right = right and not left
	held_up = up and not down
	held_down = down and not up

func press_reach() -> void:
	space_remembered = true

func release_any() -> void:
	pause_steps = 0

func build_picture(number: int) -> void:
	var data: Dictionary = pictures[number]
	picture = number
	regions = RrsSkillwayRegions.new(data.regions)
	props = RrsSkillwayProps.new(tracks, data.props)
	if not regions.has(RrsAssets.SKILLWAY_REGION_BOX_TROLLEY) and not regions.has(RrsAssets.SKILLWAY_REGION_SLIDE_HOOK):
		props.place_for_ride(mode == Mode.RIDE)
	bars.choose_swing()
	inside = false
	tubes_armed = true
	due_picture = 0
	picture_changed.emit(number)

func change_picture(number: int) -> bool:
	if not pictures.has(number):
		push_error("skillway picture %d does not exist" % number)
		return false
	build_picture(number)
	return true

func has_picture_region(number: int, region_number: int) -> bool:
	if not pictures.has(number):
		return false
	for row in pictures[number].regions:
		if int(row.number) == region_number:
			return true
	return false

func sam() -> Rect2i:
	return figure.bounds()

func touching(region_number: int) -> bool:
	return regions.touching(region_number, sam())

func rectangle_of(region_number: int) -> Rect2i:
	return regions.rectangle_of(region_number, sam(), figure.faces_left)

func center_x(rectangle: Rect2i) -> int:
	return floori((rectangle.position.x + rectangle.end.x) / 2.0)

func play(sound_name: String) -> void:
	sound.emit(sound_name)

func step(tile_callable: Callable) -> void:
	if has_left:
		return
	tile_near = tile_callable
	figure.down_held = held_down
	if not is_locked:
		if pause_steps > 0:
			pause_steps -= 1
		else:
			_decide()
	if has_left:
		return
	if not is_locked:
		if falls.pit_test():
			return
		climbing.top_test()
	if not figure.fresh:
		props.step()
	climbing.bottom_test()
	figure.step()
	climbing.bottom_test()
	_settle()
	_after_step_off()
	var body = sam()
	if body.position.x > 0 and body.end.x < SCREEN_WIDTH:
		inside = true
	if not is_locked:
		if way_out == 0:
			edges.edge_test()
			_stand_on_level()
		if figure.ready:
			reaching = false
			reach_counts = false
			if way_out != 0:
				edges.finish_way_out()
	if due_picture != 0 and not has_left:
		_enter_due_picture()
	if is_locked and figure.ready and not has_left:
		falls.continue_pending()

func finish_room() -> void:
	if has_left:
		return
	has_left = true
	left_room.emit()

func turn_to(left: bool) -> void:
	figure.turn(left)
	inside = true

func step_up_sheet() -> int:
	return RrsAssets.SAM_SKILLWAY_STEP_UP_TALL if tall_steps else RrsAssets.SAM_SKILLWAY_STEP_UP

func step_down_sheet() -> int:
	return RrsAssets.SAM_SKILLWAY_STEP_DOWN_TALL if tall_steps else RrsAssets.SAM_SKILLWAY_STEP_DOWN

func try_step_onto(region_number: int) -> bool:
	var found = regions.find(region_number, sam(), figure.faces_left)
	if found.is_empty():
		return false
	var rectangle: Rect2i = found.rectangle
	var body = sam()
	if not (rectangle.position.y < body.end.y and body.end.y < rectangle.end.y):
		return false
	var near_edge = rectangle.end.x if figure.faces_left else rectangle.position.x
	var in_reach = false
	if figure.faces_left:
		in_reach = body.position.x <= rectangle.end.x and rectangle.end.x < body.end.x
	else:
		in_reach = body.position.x < rectangle.position.x and rectangle.position.x <= body.end.x
	if not in_reach:
		return false
	figure.front_to(near_edge)
	level += 1
	walking = false
	play(RrsAssets.SKILLWAY_STEP_SOUND)
	figure.start(step_up_sheet())
	return true

func _take_space() -> bool:
	var space = space_remembered
	space_remembered = false
	if space and not reaching:
		reaching = true
		reach_started.emit()
		return true
	return false

func _decide() -> void:
	var space = _take_space()
	if walking:
		var single = held_left != held_right
		var behind = (held_right and figure.faces_left) or (held_left and not figure.faces_left)
		if not single or behind:
			figure.stand_from_move()
			walking = false
		elif held_up and _walking_up():
			pass
	if not figure.ready:
		return
	if mode == Mode.CLIMB:
		climbing.decide(space)
		return
	if space and _start_reach():
		return
	if held_up:
		if mode != Mode.BARS and _up_list():
			return
	elif held_down:
		if mode == Mode.BARS:
			if bars.drop():
				return
		elif _down_list():
			return
	if held_left != held_right:
		if mode == Mode.BARS:
			bars.swing(held_left, false)
		else:
			edges.walk(held_left)

func _walking_up() -> bool:
	if level <= 1 and falls.leap_over_pit():
		return true
	if level == 0 and not touching(RrsAssets.SKILLWAY_REGION_NO_LEAP):
		figure.stand_from_move()
		walking = false
		figure.start(RrsAssets.SAM_SKILLWAY_LEAP)
		return true
	return false

func _start_reach() -> bool:
	if mode == Mode.BARS:
		bars.swing(figure.faces_left, true)
		return true
	if level > MAX_LEVEL or touching(RrsAssets.SKILLWAY_REGION_NO_LEAP):
		return false
	var sheet = RrsAssets.SAM_SKILLWAY_REACH_TILE if tile_near.call(sam()) else RrsAssets.SAM_SKILLWAY_REACH_FLOOR
	reach_counts = true
	reach_right = not figure.faces_left
	figure.start(sheet)
	return true

func _up_list() -> bool:
	pressed_up.emit()
	if due_picture != 0:
		return false
	if level == 0 and try_step_onto(RrsAssets.SKILLWAY_REGION_BOX):
		return true
	if climbing.enter_rope() or climbing.enter_pole():
		return true
	if not held_left and not held_right and touching(RrsAssets.SKILLWAY_REGION_DOOR_UP):
		way_out = RrsAssets.SKILLWAY_REGION_DOOR_UP
		figure.start(RrsAssets.SAM_SKILLWAY_DOOR_OPEN)
		return true
	if level <= 1 and _step_onto_obstacle_front():
		return true
	if level == 1 and try_step_onto(RrsAssets.SKILLWAY_REGION_BOX_SECOND):
		return true
	if level == 1 and _hang_on():
		return true
	if level == MAX_LEVEL and touching(RrsAssets.SKILLWAY_REGION_SLIDE_HOOK):
		figure.turn(true)
		_start_ride(RrsAssets.SAM_SKILLWAY_SLIDE, SLIDE_START, RrsAssets.SKILLWAY_SLIDE_SOUND)
		return true
	if touching(RrsAssets.SKILLWAY_REGION_NO_LEAP):
		reach_counts = false
		figure.start(RrsAssets.SAM_SKILLWAY_REACH_FLOOR)
		return true
	if held_left == held_right:
		figure.start(RrsAssets.SAM_SKILLWAY_JUMP)
		return true
	if level == 0 and not regions.has(RrsAssets.SKILLWAY_REGION_PIT):
		turn_to(held_left)
		figure.start(RrsAssets.SAM_SKILLWAY_LEAP)
		return true
	return false

func _step_onto_obstacle_front() -> bool:
	var box_number = RrsAssets.SKILLWAY_REGION_BOX if level == 0 else RrsAssets.SKILLWAY_REGION_BOX_SECOND
	var box = regions.find(box_number, sam(), figure.faces_left)
	var obstacle = regions.find(RrsAssets.SKILLWAY_REGION_OBSTACLE, sam(), figure.faces_left)
	if box.is_empty() or obstacle.is_empty():
		return false
	if not RrsSkillwayRules.overlaps(box.rectangle, obstacle.rectangle):
		return false
	if level == 0 and box.rectangle.position.y > obstacle.rectangle.position.y:
		return false
	return try_step_onto(RrsAssets.SKILLWAY_REGION_OBSTACLE)

func _hang_on() -> bool:
	var found = regions.find(RrsAssets.SKILLWAY_REGION_BOX_SECOND, sam(), figure.faces_left)
	if found.is_empty() or not found.overlaps:
		return false
	var bar: Rect2i = found.rectangle
	if not bar.position.y < sam().position.y:
		return false
	var trolley = regions.has(RrsAssets.SKILLWAY_REGION_BOX_TROLLEY)
	if trolley:
		figure.turn(true)
	var offset = HANG_OFFSET_LEFT if figure.faces_left else HANG_OFFSET_RIGHT
	var place = Vector2i(center_x(bar) - offset, ground - LEVEL_HEIGHT)
	if trolley:
		_start_ride(RrsAssets.SAM_SKILLWAY_RIDE_TROLLEY, place, RrsAssets.SKILLWAY_TROLLEY_SOUND)
	else:
		mode = Mode.BARS
		walking = false
		hand = 0
		figure.start(RrsAssets.SAM_SKILLWAY_HANG_ON, place)
	return true

func _start_ride(sheet: int, place: Vector2i, sound_name: String) -> void:
	mode = Mode.RIDE
	ride_sheet = sheet
	walking = false
	play(sound_name)
	figure.start(sheet, place)

func _down_list() -> bool:
	if touching(RrsAssets.SKILLWAY_REGION_HATCH_ROPE) and climbing.not_behind(rectangle_of(RrsAssets.SKILLWAY_REGION_HATCH_ROPE)):
		if has_picture_region(picture - 4, RrsAssets.SKILLWAY_REGION_ROPE):
			return climbing.enter_from_above(false)
	if touching(RrsAssets.SKILLWAY_REGION_HATCH_POLE) and climbing.not_behind(rectangle_of(RrsAssets.SKILLWAY_REGION_HATCH_POLE)):
		if has_picture_region(picture - 4, RrsAssets.SKILLWAY_REGION_POLE):
			return climbing.enter_from_above(true)
	if level <= MAX_LEVEL:
		figure.start(RrsAssets.SAM_SKILLWAY_CROUCH)
		return true
	return false

func _settle() -> void:
	if not figure.is_standing():
		return
	if mode == Mode.PIT_LEAP:
		mode = Mode.GROUND
	elif mode == Mode.RIDE:
		mode = Mode.GROUND
		if ride_sheet == RrsAssets.SAM_SKILLWAY_SLIDE:
			level = 0
			ground = START_GROUND
			figure.stand_at(Vector2i(figure.corner.x, START_GROUND), figure.faces_left)
		else:
			level = 1
		ride_sheet = 0
	if drop_ground:
		ground = figure.corner.y
		drop_ground = false
	_stand_on_level()

func _stand_on_level() -> void:
	var height = ground - LEVEL_HEIGHT * level
	if mode == Mode.GROUND and figure.is_standing() and absi(figure.corner.y - height) > HEIGHT_TOLERANCE:
		figure.stand_at(Vector2i(figure.corner.x, height), figure.faces_left)

func _after_step_off() -> void:
	var ended = figure.ended_sheet
	if ended != RrsAssets.SAM_SKILLWAY_STEP_OFF_ROPE and ended != RrsAssets.SAM_SKILLWAY_STEP_OFF_POLE:
		return
	if not touching(RrsAssets.SKILLWAY_REGION_OBSTACLE):
		return
	var obstacle = rectangle_of(RrsAssets.SKILLWAY_REGION_OBSTACLE)
	if figure.faces_left:
		figure.front_to(obstacle.end.x - 20)
		if figure.bounds().end.x > SCREEN_WIDTH - 1:
			figure.front_to(obstacle.position.x + 20 - RrsSkillwayFigure.STAND_SIZE.x)
	else:
		figure.front_to(obstacle.position.x + 20)

func _enter_due_picture() -> void:
	var delta = -SCREEN_WIDTH if due_picture > picture else SCREEN_WIDTH
	var was_walking = walking
	if not change_picture(due_picture):
		due_picture = 0
		return
	figure.shift(Vector2i(delta, 0))
	walking = true
	edges.edge_test()
	walking = walking and was_walking

func _on_command(command_x: int, command_y: int) -> int:
	if command_x == RrsAssets.SKILLWAY_COMMAND_TILE_TEST:
		if reach_counts:
			reached.emit(sam(), command_y, figure.faces_left, reach_right)
		return 0
	if command_x != RrsAssets.SKILLWAY_COMMAND_LAND:
		return 0
	if command_y == RrsAssets.SKILLWAY_PROP_LANDING:
		return _land_on_prop()
	var prop = props.find(command_y, sam())
	if prop.is_empty():
		return 0
	var ring = command_y == RrsAssets.SKILLWAY_PROP_RING
	props.start(prop, ring and figure.faces_left)
	if command_y == RrsAssets.SKILLWAY_PROP_SPLASH:
		play(RrsAssets.SKILLWAY_SPLASH_SOUND)
	return 0

func _land_on_prop() -> int:
	var prop = props.find(RrsAssets.SKILLWAY_PROP_LANDING, sam())
	var counts = props.counts_for_landing(prop, sam())
	if figure.sheet == RrsAssets.SAM_SKILLWAY_JUMP and level == 0:
		counts = false
	var ahead = JUMP_LAND_AHEAD if counts else JUMP_MISS_AHEAD
	if figure.faces_left:
		ahead = -ahead
	var moves_ahead = figure.sheet == RrsAssets.SAM_SKILLWAY_LEAP_PIT or figure.sheet == RrsAssets.SAM_SKILLWAY_STEP_UP
	if counts:
		props.start(prop)
		play(props.landing_sound(prop))
	if moves_ahead:
		figure.shift(Vector2i(ahead, 0))
	return 0 if counts else MISS_SKIP

func _on_handoff(current: int, next: int) -> int:
	return climbing.handoff(current, next)
