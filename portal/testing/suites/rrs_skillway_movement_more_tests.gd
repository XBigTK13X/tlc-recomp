extends RefCounted

const Support = preload("res://testing/suites/rrs_skillway_movement_support.gd")
const Names = preload("res://game/rrs/rrs_assets.gd")
const Mode = RrsSkillwayMovement.Mode
const Kind = RrsSkillwayMovement.Kind

func run(runner: Node) -> void:
	_test_rope(runner)
	_test_top_and_bottom(runner)
	_test_hatches(runner)
	_test_poles(runner)
	_test_bars(runner)
	_test_rides(runner)
	_test_pits(runner)
	_test_falls(runner)
	_test_tubes(runner)
	_test_way_outs(runner)
	_test_reach(runner)

func _tick_until(movement: RrsSkillwayMovement, check: Callable, limit: int = 40) -> bool:
	for index in limit:
		Support.tick(movement)
		if check.call():
			return true
	return false

func _climber(regions: Array, kind: int = Kind.ROPE, left: bool = false, left_edge: int = 100, top: int = 300, overrides: Dictionary = {}, extra: Dictionary = {}) -> RrsSkillwayMovement:
	var movement = Support.make(regions, [], extra, overrides)
	Support.begin(movement, left_edge, top, left)
	movement.mode = Mode.CLIMB
	movement.kind = kind
	return movement

func _test_rope(runner: Node) -> void:
	var rope = Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 480)
	var left_grab = Support.make([rope])
	Support.begin(left_grab, 100, 300, true)
	Support.hold(left_grab, "u")
	Support.tick(left_grab)
	runner.assert_eq([left_grab.figure.sheet, left_grab.figure.corner.x], [Names.SAM_SKILLWAY_ENTER_ROPE, 140], "rope grabbed facing left")
	var behind = Support.make([rope])
	Support.begin(behind, 200, 300, false)
	Support.hold(behind, "u")
	Support.tick(behind)
	runner.assert_true(behind.mode != Mode.CLIMB, "rope not grabbed from behind")
	var climber = _climber([rope])
	Support.hold(climber, "u")
	Support.tick(climber)
	runner.assert_eq(climber.figure.sheet, Names.SAM_SKILLWAY_CLIMB_ROPE_UP, "rope climbs up")
	var short = _climber([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 400, 160, 480)])
	Support.hold(short, "u")
	Support.tick(short)
	runner.assert_true(short.figure.is_standing(), "rope stays when its top is below him")
	var down = _climber([rope])
	Support.hold(down, "d")
	Support.tick(down)
	runner.assert_eq(down.figure.sheet, Names.SAM_SKILLWAY_CLIMB_ROPE_DOWN, "rope climbs down")
	var bottom = _climber([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 440)])
	Support.hold(bottom, "d")
	Support.tick(bottom)
	runner.assert_eq([bottom.figure.sheet, bottom.mode, bottom.pause_steps, bottom.level], [Names.SAM_SKILLWAY_STEP_OFF_ROPE, Mode.GROUND, 24, 0], "rope steps off with a pause")
	bottom.release_any()
	runner.assert_eq(bottom.pause_steps, 0, "rope pause ends on a key release")
	var hold = Support.track([Support.cel(0), Support.code(-500, 100, Names.SAM_SKILLWAY_HOLD_ROPE)])
	var chained = _climber([rope], Kind.ROPE, false, 100, 300, {Names.SAM_SKILLWAY_CLIMB_ROPE_UP: hold})
	Support.hold(chained, "u")
	Support.tick(chained, 3)
	runner.assert_eq(chained.figure.sheet, Names.SAM_SKILLWAY_CLIMB_ROPE_UP, "rope held Up shows no hold")
	var released = _climber([rope], Kind.ROPE, false, 100, 300, {Names.SAM_SKILLWAY_CLIMB_ROPE_UP: hold})
	Support.hold(released, "u")
	Support.tick(released)
	Support.hold(released, "")
	Support.tick(released, 2)
	runner.assert_eq(released.figure.sheet, Names.SAM_SKILLWAY_HOLD_ROPE, "rope hold shows when Up is released")

func _top_case(hatch: Rect2i, left: bool, kind: int = Kind.ROPE, above_regions: Array = []) -> RrsSkillwayMovement:
	var regions = [{"number": Names.SKILLWAY_REGION_HATCH_ROPE, "rectangle": hatch}]
	regions.append_array(above_regions)
	var movement = _climber([], kind, left, 100, 300, {}, {Support.ABOVE: {"regions": regions, "props": []}})
	movement.figure.stand_at(Vector2i(100, -150), left)
	Support.tick(movement)
	return movement

func _test_top_and_bottom(runner: Node) -> void:
	var left = _top_case(Support.rect(300, 250, 400, 480), true)
	runner.assert_eq([left.picture, left.pause_steps, left.mode, left.figure.corner], [Support.ABOVE, 24, Mode.GROUND, Vector2i(236, 300)], "top places him left of the hatch")
	var right = _top_case(Support.rect(300, 250, 400, 480), false)
	runner.assert_eq(right.figure.corner.x, 380, "top places him right of the hatch")
	var edge_left = _top_case(Support.rect(0, 250, 50, 480), true)
	runner.assert_eq(edge_left.figure.corner.x, -14, "top at the left screen edge uses the far side")
	var edge_right = _top_case(Support.rect(560, 250, 640, 480), false)
	runner.assert_eq(edge_right.figure.corner.x, 496, "top at the right screen edge uses the far side")
	var exit_rope = _climber([Support.region(Names.SKILLWAY_REGION_ROPE_EXIT, 120, 0, 160, 480)])
	var rooms = Support.counter(exit_rope.left_room)
	exit_rope.figure.stand_at(Vector2i(100, -150), false)
	Support.tick(exit_rope, 2)
	runner.assert_eq(rooms.size(), 1, "top with region 30 ends the room once")
	var pole = _top_case(Support.rect(300, 250, 400, 480), false, Kind.POLE, [Support.region(Names.SKILLWAY_REGION_FLOOR_LOWER, 0, 440, 640, 480)])
	pole.figure.stand_at(Vector2i(100, -150), false)
	runner.assert_eq([pole.mode, pole.picture], [Mode.CLIMB, Support.ABOVE], "top of a pole stays on the pole")
	var below = _climber([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 700)], Kind.ROPE, false, 100, 400)
	below.figure.stand_at(Vector2i(100, 400), false)
	Support.hold(below, "d")
	Support.tick(below)
	runner.assert_eq([below.picture, below.pause_steps, below.figure.corner.y, below.mode], [Support.BELOW, 24, -80, Mode.CLIMB], "bottom goes down a floor 480 higher")

func _test_hatches(runner: Node) -> void:
	var rope_below = {Support.BELOW: {"regions": [Support.region(Names.SKILLWAY_REGION_ROPE, 200, 0, 240, 480)], "props": []}}
	var rope = Support.make([Support.region(Names.SKILLWAY_REGION_HATCH_ROPE, 100, 300, 200, 480)], [], rope_below)
	Support.begin(rope)
	Support.hold(rope, "d")
	Support.tick(rope)
	runner.assert_eq([rope.picture, rope.figure.sheet, rope.figure.corner, rope.kind, rope.pause_steps], [Support.BELOW, Names.SAM_SKILLWAY_ENTER_ROPE_ABOVE, Vector2i(140, 300), Kind.ROPE, 24], "hatch down onto a rope below")
	var pole_below = {Support.BELOW: {"regions": [Support.region(Names.SKILLWAY_REGION_POLE, 200, 0, 240, 480)], "props": []}}
	var pole = Support.make([Support.region(Names.SKILLWAY_REGION_HATCH_POLE, 100, 300, 200, 480)], [], pole_below)
	Support.begin(pole)
	Support.hold(pole, "d")
	Support.tick(pole)
	runner.assert_eq([pole.figure.sheet, pole.figure.corner.x, pole.kind], [Names.SAM_SKILLWAY_ENTER_POLE_ABOVE, 122, Kind.POLE], "hatch down onto a pole below")
	var bare = Support.make([Support.region(Names.SKILLWAY_REGION_HATCH_ROPE, 100, 300, 200, 480)])
	Support.begin(bare)
	Support.hold(bare, "d")
	Support.tick(bare)
	runner.assert_eq([bare.picture, bare.figure.sheet], [Support.HOME, Names.SAM_SKILLWAY_CROUCH], "hatch without a rope below crouches")

func _test_poles(runner: Node) -> void:
	var field = [Support.region(Names.SKILLWAY_REGION_POLE_STANDING, 150, 0, 190, 480), Support.region(Names.SKILLWAY_REGION_NO_DROP, 170, 0, 400, 480)]
	var right = _climber(field, Kind.POLE)
	Support.hold(right, "r")
	Support.tick(right)
	runner.assert_eq([right.figure.sheet, right.figure.faces_left], [Names.SAM_SKILLWAY_NEXT_POLE_RIGHT, false], "pole field right while facing right")
	var turned = _climber(field, Kind.POLE, true)
	Support.hold(turned, "r")
	Support.tick(turned)
	runner.assert_eq([turned.figure.sheet, turned.figure.faces_left], [Names.SAM_SKILLWAY_NEXT_POLE_LEFT, true], "pole field right while facing left keeps the side")
	var left_field = [Support.region(Names.SKILLWAY_REGION_POLE_STANDING, 150, 0, 190, 480), Support.region(Names.SKILLWAY_REGION_NO_LEAP, 100, 0, 160, 480)]
	var left = _climber(left_field, Kind.POLE, true)
	Support.hold(left, "l")
	Support.tick(left)
	runner.assert_eq(left.figure.sheet, Names.SAM_SKILLWAY_NEXT_POLE_RIGHT, "pole field left while facing left")
	var field_stay = _climber([Support.region(Names.SKILLWAY_REGION_POLE_STANDING, 120, 0, 160, 440), Support.region(Names.SKILLWAY_REGION_NO_LEAP, 0, 0, 20, 20)], Kind.POLE)
	Support.hold(field_stay, "d")
	Support.tick(field_stay)
	runner.assert_eq([field_stay.figure.sheet, field_stay.pause_steps, field_stay.mode], [0, 0, Mode.CLIMB], "pole field has no step off")
	var bar = [Support.region(Names.SKILLWAY_REGION_POLE_STANDING, 120, 0, 160, 480), Support.region(Names.SKILLWAY_REGION_POLE_BAR, 150, 280, 230, 330)]
	var grab = _climber(bar, Kind.POLE)
	Support.hold(grab, "r")
	Support.tick(grab)
	runner.assert_eq([grab.figure.sheet, grab.figure.corner, grab.mode], [Names.SAM_SKILLWAY_HANG_START, Vector2i(176, 255), Mode.BARS], "pole bar grabbed to the right")
	var grab_left = _climber(bar, Kind.POLE, true, 200)
	Support.hold(grab_left, "l")
	Support.tick(grab_left)
	runner.assert_eq([grab_left.figure.sheet, grab_left.figure.corner], [Names.SAM_SKILLWAY_HANG_START, Vector2i(106, 255)], "pole bar grabbed to the left")

func _hanger(regions: Array, left: bool = false, left_edge: int = 100) -> RrsSkillwayMovement:
	var movement = Support.make(regions)
	Support.begin(movement, left_edge, 300, left)
	movement.mode = Mode.BARS
	return movement

func _test_bars(runner: Node) -> void:
	var swing = _hanger([])
	Support.hold(swing, "r")
	Support.tick(swing)
	runner.assert_eq([swing.figure.sheet, swing.hand], [Names.SAM_SKILLWAY_SWING_FIRST, 1], "bars first hand")
	_tick_until(swing, func(): return swing.figure.is_standing())
	Support.tick(swing)
	runner.assert_eq(swing.figure.sheet, Names.SAM_SKILLWAY_SWING_SECOND, "bars second hand")
	var turn = _hanger([])
	Support.hold(turn, "l")
	Support.tick(turn)
	runner.assert_eq([turn.figure.faces_left, turn.figure.corner.x], [true, 108], "bars turning left moves 8")
	var low = _hanger([Support.region(Names.SKILLWAY_REGION_FLOOR_LOWER, 0, 440, 640, 480)])
	Support.hold(low, "l")
	Support.tick(low)
	runner.assert_eq([low.figure.corner.x, low.figure.sheet], [112, Names.SAM_SKILLWAY_SWING_LOW_FIRST], "bars turning with region 4 moves 12")
	var right_turn = _hanger([], true)
	Support.hold(right_turn, "r")
	Support.tick(right_turn)
	runner.assert_eq(right_turn.figure.corner.x, 92, "bars turning right moves -8")
	var wall = Support.region(Names.SKILLWAY_REGION_OBSTACLE, 150, 300, 250, 461)
	var drop = _hanger([wall], true, 200)
	Support.hold(drop, "l")
	Support.tick(drop)
	runner.assert_eq([drop.figure.sheet, drop.level], [Names.SAM_SKILLWAY_DROP, 1], "bars region 9 drops him")
	var forbidden = _hanger([wall, Support.region(Names.SKILLWAY_REGION_NO_DROP, 150, 300, 250, 461)], true, 200)
	Support.hold(forbidden, "l")
	Support.tick(forbidden)
	runner.assert_eq([forbidden.figure.is_standing(), forbidden.mode], [true, Mode.BARS], "bars region 8 keeps him hanging at the end")
	var lower = _hanger([wall, Support.region(Names.SKILLWAY_REGION_FLOOR_LOWER, 0, 440, 640, 480)], true, 200)
	Support.hold(lower, "l")
	Support.tick(lower)
	runner.assert_eq([lower.level, lower.figure.bounds().position.y], [0, 178], "bars drop onto region 4")
	var down = _hanger([])
	Support.hold(down, "d")
	Support.tick(down)
	runner.assert_eq([down.figure.sheet, down.level, down.mode], [Names.SAM_SKILLWAY_DROP, 1, Mode.GROUND], "bars Down drops to level 1")

func _test_rides(runner: Node) -> void:
	var ride_track = Support.track([Support.cel(0), Support.cel(0), Support.cel(0), Support.cel(0), Support.cel(0), Support.finish()])
	var extra = {Support.PREVIOUS: {"regions": [], "props": [Support.prop(Names.SKILLWAY_PROP_TROLLEY, 0, 0, 10, 10)]}}
	var trolley = Support.make([Support.region(Names.SKILLWAY_REGION_BOX_TROLLEY, 100, 200, 300, 350)], [], extra, {Names.SAM_SKILLWAY_RIDE_TROLLEY: ride_track})
	var heard = Support.sounds(trolley)
	Support.begin(trolley, 100, 242, false, 1)
	Support.hold(trolley, "u")
	Support.tick(trolley)
	runner.assert_eq([trolley.figure.sheet, trolley.mode, trolley.figure.faces_left, heard], [Names.SAM_SKILLWAY_RIDE_TROLLEY, Mode.RIDE, true, [Names.SKILLWAY_TROLLEY_SOUND]], "trolley ride starts facing left")
	Support.hold(trolley, "")
	trolley.figure.shift(Vector2i(-250, 0))
	Support.tick(trolley)
	runner.assert_eq(trolley.picture, Support.PREVIOUS, "trolley runs into the previous picture")
	var prop = trolley.props.first_of(Names.SKILLWAY_PROP_TROLLEY)
	runner.assert_eq([prop.corner, prop.event], [Vector2i(1073, 49), 6], "trolley prop is placed and runs on")
	_tick_until(trolley, func(): return trolley.figure.is_standing())
	runner.assert_eq([trolley.level, trolley.mode], [1, Mode.GROUND], "trolley ride ends on level 1")
	var slide = Support.make([Support.region(Names.SKILLWAY_REGION_SLIDE_HOOK, 100, 300, 300, 480)])
	Support.begin(slide, 100, 184, false, 2)
	Support.hold(slide, "u")
	Support.tick(slide)
	runner.assert_eq([slide.figure.sheet, slide.figure.faces_left], [Names.SAM_SKILLWAY_SLIDE, true], "slide starts facing left")
	_tick_until(slide, func(): return slide.figure.is_standing())
	runner.assert_eq([slide.level, slide.figure.corner.y, slide.mode], [0, 300, Mode.GROUND], "slide ends on level 0 at y 300")

func _pit_case(extra_regions: Array = [], props: Array = [], extra: Dictionary = {}, pit: Rect2i = Support.rect(120, 440, 400, 480)) -> RrsSkillwayMovement:
	var regions = [{"number": Names.SKILLWAY_REGION_PIT, "rectangle": pit}]
	regions.append_array(extra_regions)
	var movement = Support.make(regions, props, extra)
	movement.start(Support.HOME, Vector2i(100, 300), false, 0, false)
	return movement

func _test_pits(runner: Node) -> void:
	var pit = _pit_case()
	var fells = Support.counter(pit.fell)
	Support.tick(pit)
	runner.assert_eq([pit.is_locked, pit.picture], [true, Support.HOME], "pit over it he falls and is locked")
	Support.hold(pit, "r")
	Support.tick(pit)
	runner.assert_eq([pit.picture, fells.size(), pit.figure.sheet, pit.walking], [Support.BELOW, 1, Names.SAM_SKILLWAY_FALL_FLOOR, false], "pit locked keys do nothing and the fall lands")
	var last = _pit_case()
	Support.hold(last, "u")
	var started = last.falls.pit_test()
	runner.assert_eq([started, last.figure.sheet, last.mode, last.sam().end.x, last.is_locked], [true, Names.SAM_SKILLWAY_LEAP_PIT, Mode.PIT_LEAP, 120, false], "pit last moment Up leaps")
	var forbidden = _pit_case([Support.region(Names.SKILLWAY_REGION_NO_LEAP, 0, 0, 640, 480)])
	Support.hold(forbidden, "u")
	forbidden.falls.pit_test()
	runner.assert_true(forbidden.is_locked, "pit region 7 forbids the last moment leap")
	var walker = _pit_case([], [], {}, Support.rect(190, 440, 400, 480))
	Support.hold(walker, "r")
	Support.tick(walker)
	Support.hold(walker, "ur")
	Support.tick(walker)
	runner.assert_eq([walker.figure.sheet, walker.mode], [Names.SAM_SKILLWAY_LEAP_PIT, Mode.PIT_LEAP], "pit walking with Up leaps over it")
	var barred = _pit_case([Support.region(Names.SKILLWAY_REGION_NO_LEAP, 0, 0, 640, 480)], [], {}, Support.rect(190, 440, 400, 480))
	Support.hold(barred, "r")
	Support.tick(barred)
	Support.hold(barred, "ur")
	Support.tick(barred)
	runner.assert_eq(barred.figure.sheet, Names.SAM_SKILLWAY_WALK, "pit region 7 forbids the leap")

func _test_falls(runner: Node) -> void:
	var hatch = _pit_case([Support.region(Names.SKILLWAY_REGION_HATCH_ROPE, 300, 400, 400, 480)])
	Support.tick(hatch)
	runner.assert_eq([hatch.figure.sheet, hatch.sam().end.x], [Names.SAM_SKILLWAY_FALL_HATCH, 370], "fall through a hatch")
	_tick_until(hatch, func(): return hatch.picture == Support.BELOW)
	runner.assert_eq(hatch.picture, Support.BELOW, "fall through a hatch lands below")
	var with_prop = _pit_case([], [Support.prop(Names.SKILLWAY_PROP_PIT, 50, 100, 90, 140)])
	Support.tick(with_prop)
	runner.assert_eq([with_prop.figure.sheet, with_prop.figure.corner], [Names.SAM_SKILLWAY_FALL_PROP, Vector2i(138, -41)], "fall with the prop in the pit")
	var water_below = {Support.BELOW: {"regions": [], "props": [Support.prop(Names.SKILLWAY_PROP_SPLASH, 0, 0, 10, 10)]}}
	var water = _pit_case([], [], water_below)
	Support.tick(water, 2)
	var splash = water.props.first_of(Names.SKILLWAY_PROP_SPLASH)
	runner.assert_eq([water.figure.sheet, water.figure.corner, water.figure.faces_left, splash.corner], [Names.SAM_SKILLWAY_FALL_WATER, Vector2i(399, 300), false, Vector2i(256, 383)], "fall into water")
	var floor_below = {Support.BELOW: {"regions": [Support.region(Names.SKILLWAY_REGION_FLOOR_LOWER, 0, 440, 640, 480)], "props": []}}
	var floor = _pit_case([], [], floor_below)
	var heard = Support.sounds(floor)
	Support.tick(floor, 2)
	runner.assert_eq([floor.figure.corner.y, heard], [293, [Names.SKILLWAY_FALL_LAND_SOUND]], "fall onto a floor below with its sound")

func _test_tubes(runner: Node) -> void:
	var above = {Support.ABOVE: {"regions": [], "props": [Support.prop(Names.SKILLWAY_PROP_TUBE, 500, 100, 540, 200)]}}
	var wall = Support.region(Names.SKILLWAY_REGION_WALL_RIGHT, 300, 0, 340, 480)
	var up = Support.make([Support.region(Names.SKILLWAY_REGION_TUBE_UP, 250, 300, 300, 480), wall], [], above)
	var heard = Support.sounds(up)
	Support.begin(up)
	Support.hold(up, "r")
	var arrived = _tick_until(up, func(): return up.picture == Support.ABOVE)
	runner.assert_true(arrived, "tube up changes the picture")
	runner.assert_eq([up.figure.sheet, up.figure.faces_left, up.tubes_armed, up.is_locked, heard], [Names.SAM_SKILLWAY_TUBE_OUT, true, false, false, [Names.SKILLWAY_TUBE_OUT_SOUND]], "tube turns him round and is not armed")
	Support.tick(up, 4)
	runner.assert_eq(up.picture, Support.ABOVE, "tube is not taken again")
	var down = Support.make([Support.region(Names.SKILLWAY_REGION_TUBE_DOWN, 250, 300, 300, 480), wall])
	Support.begin(down)
	Support.hold(down, "r")
	runner.assert_true(_tick_until(down, func(): return down.picture == Support.BELOW), "tube down changes the picture")

func _way_out(number: int) -> RrsSkillwayMovement:
	var movement = Support.make([Support.region(number, 300, 250, 340, 480)])
	Support.begin(movement)
	Support.hold(movement, "r")
	_tick_until(movement, func(): return movement.way_out == number)
	return movement

func _test_way_outs(runner: Node) -> void:
	var exit = Support.make([Support.region(Names.SKILLWAY_REGION_DOOR_SIDE_EXIT, 300, 250, 340, 480)])
	var rooms = Support.counter(exit.left_room)
	var heard = Support.sounds(exit)
	Support.begin(exit)
	Support.hold(exit, "r")
	_tick_until(exit, func(): return exit.way_out == Names.SKILLWAY_REGION_DOOR_SIDE_EXIT)
	runner.assert_eq([exit.figure.sheet, exit.picture, rooms.size(), heard], [Names.SAM_SKILLWAY_SIDE_DOOR, Support.HOME, 0, [Names.SKILLWAY_SIDE_DOOR_SOUND]], "way out 33 starts the move first")
	Support.tick(exit, 8)
	runner.assert_eq(rooms.size(), 1, "way out 33 ends the room once")
	var cases = [
		[Names.SKILLWAY_REGION_DOOR_SIDE_DOWN, Support.BELOW, Names.SAM_SKILLWAY_SIDE_DOOR],
		[Names.SKILLWAY_REGION_DOOR_SIDE_UP, Support.ABOVE, Names.SAM_SKILLWAY_SIDE_DOOR],
		[Names.SKILLWAY_REGION_STAIRS_DOWN, Support.BELOW, Names.SAM_SKILLWAY_STAIRS_DOWN],
		[Names.SKILLWAY_REGION_STAIRS_UP, Support.ABOVE, Names.SAM_SKILLWAY_STAIRS_UP],
	]
	for case in cases:
		var movement = _way_out(case[0])
		var sheet = movement.figure.sheet
		var before = movement.picture
		_tick_until(movement, func(): return movement.way_out == 0)
		runner.assert_eq([sheet, before, movement.picture, movement.pause_steps, movement.figure.faces_left, movement.inside], [case[2], Support.HOME, case[1], 12, true, true], "way out %d changes the floor after the move" % case[0])
	var door = Support.make([Support.region(Names.SKILLWAY_REGION_DOOR_UP, 120, 0, 160, 480)])
	var door_rooms = Support.counter(door.left_room)
	Support.begin(door)
	Support.hold(door, "u")
	Support.tick(door, 8)
	runner.assert_eq(door_rooms.size(), 1, "door 31 ends the room after its move")

func _tick_with(movement: RrsSkillwayMovement, tile: Callable) -> void:
	movement.step(tile)

func _test_reach(runner: Node) -> void:
	var near = Support.make([])
	var started = Support.counter(near.reach_started)
	Support.begin(near)
	near.press_reach()
	_tick_with(near, Support.any_tile)
	runner.assert_eq([near.figure.sheet, started.size()], [Names.SAM_SKILLWAY_REACH_TILE, 1], "reach 15706 near a tile")
	var away = Support.make([])
	Support.begin(away)
	away.press_reach()
	_tick_with(away, Support.no_tile)
	runner.assert_eq(away.figure.sheet, Names.SAM_SKILLWAY_REACH_FLOOR, "reach 15705 without a tile")
	var barred = Support.make([Support.region(Names.SKILLWAY_REGION_NO_LEAP, 0, 0, 640, 480)])
	Support.begin(barred)
	barred.press_reach()
	_tick_with(barred, Support.any_tile)
	runner.assert_true(barred.figure.is_standing(), "reach none at region 7")
	var track = Support.track([Support.cel(0), Support.code(-500, Names.SKILLWAY_COMMAND_TILE_TEST, 7), Support.cel(0), Support.finish()])
	var taken = Support.make([], [], {}, {Names.SAM_SKILLWAY_REACH_FLOOR: track})
	var log = []
	taken.reached.connect(func(rectangle, event_y, faces_left, reaches_right): log.append([event_y, faces_left, reaches_right]))
	Support.begin(taken)
	taken.press_reach()
	Support.tick(taken, 3)
	runner.assert_eq(log, [[7, false, true]], "reach raises reached after Space")
	var stretch = Support.make([Support.region(Names.SKILLWAY_REGION_NO_LEAP, 100, 300, 300, 480)], [], {}, {Names.SAM_SKILLWAY_REACH_FLOOR: track})
	var stretch_log = []
	stretch.reached.connect(func(rectangle, event_y, faces_left, reaches_right): stretch_log.append(event_y))
	Support.begin(stretch)
	Support.hold(stretch, "u")
	Support.tick(stretch, 4)
	runner.assert_eq([stretch_log, stretch.figure.sheet], [[], Names.SAM_SKILLWAY_REACH_FLOOR], "reach U9 stretch raises nothing")
	var rope = _climber([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 480)])
	Support.hold(rope, "r")
	rope.press_reach()
	Support.tick(rope)
	runner.assert_eq(rope.figure.sheet, Names.SAM_SKILLWAY_REACH_ROPE_FACING, "reach on a rope to the held side")
	var other = _climber([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 480)], Kind.ROPE, true)
	Support.hold(other, "r")
	other.press_reach()
	Support.tick(other)
	runner.assert_eq(other.figure.sheet, Names.SAM_SKILLWAY_REACH_ROPE_OTHER, "reach on a rope to the other side")
