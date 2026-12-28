extends RefCounted

const Support = preload("res://testing/suites/rrs_skillway_movement_support.gd")
const MoreTests = preload("res://testing/suites/rrs_skillway_movement_more_tests.gd")
const Names = preload("res://game/rrs/rrs_assets.gd")

func run(runner: Node) -> void:
	_test_finding_regions(runner)
	_test_figure_events(runner)
	_test_figure_places(runner)
	_test_walking(runner)
	_test_screen_edges(runner)
	_test_walking_blocks(runner)
	_test_levels(runner)
	_test_landing_on_props(runner)
	_test_up_list(runner)
	MoreTests.new().run(runner)

func _test_finding_regions(runner: Node) -> void:
	var sam = Support.rect(150, 300, 234, 461)
	var rows = [
		Support.region(Names.SKILLWAY_REGION_OBSTACLE, 240, 300, 300, 400),
		Support.region(Names.SKILLWAY_REGION_OBSTACLE, 100, 300, 160, 400),
	]
	var regions = RrsSkillwayRegions.new(rows)
	var found = regions.find(Names.SKILLWAY_REGION_OBSTACLE, sam, false)
	runner.assert_eq(found.stored, rows[1].rectangle, "region F1 overlap beats a nearer row")
	var equal = RrsSkillwayRegions.new([
		Support.region(Names.SKILLWAY_REGION_BOX, 300, 300, 400, 400),
		Support.region(Names.SKILLWAY_REGION_BOX, 300, 300, 400, 450),
	])
	runner.assert_eq(equal.find(Names.SKILLWAY_REGION_BOX, sam, false).stored.end.y, 400, "region F2 first of equals")
	var nearest = RrsSkillwayRegions.new([
		Support.region(Names.SKILLWAY_REGION_BOX, 400, 300, 500, 400),
		Support.region(Names.SKILLWAY_REGION_BOX, 300, 300, 350, 400),
	])
	runner.assert_eq(nearest.find(Names.SKILLWAY_REGION_BOX, sam, false).stored.position.x, 300, "region F2 nearest row")
	var trolley = RrsSkillwayRegions.new([Support.region(Names.SKILLWAY_REGION_BOX_TROLLEY, 0, 0, 10, 10)])
	runner.assert_true(trolley.has(Names.SKILLWAY_REGION_BOX_SECOND), "region F4 41 finds 42")
	runner.assert_eq(trolley.find(Names.SKILLWAY_REGION_BOX_SECOND, sam, false).number, Names.SKILLWAY_REGION_BOX_TROLLEY, "region F4 returns the 42 row")
	var longer = RrsSkillwayRegions.lengthen(Support.rect(-5, -5, 700, 500))
	runner.assert_eq([longer.position.x, longer.position.y, longer.end.x, longer.end.y], [-645, -485, 1340, 980], "region F5 four edges")
	var touching = RrsSkillwayRegions.new([Support.region(Names.SKILLWAY_REGION_BOX, 234, 300, 300, 400)])
	runner.assert_true(not touching.touching(Names.SKILLWAY_REGION_BOX, sam), "region touching edges do not overlap")
	var limits = RrsSkillwayRegions.new([
		Support.region(Names.SKILLWAY_REGION_WALL_LEFT, 0, 0, 40, 480),
		Support.region(Names.SKILLWAY_REGION_WALL_LEFT, 0, 0, 60, 480),
	])
	runner.assert_eq([limits.limit_left, limits.limit_right], [60, RrsSkillwayRegions.NO_LIMIT_RIGHT], "region F6 last limit wins, none means open")

func _figure(events: Array, left: bool = false, sheet: int = Names.SAM_SKILLWAY_WALK) -> RrsSkillwayFigure:
	var figure = RrsSkillwayFigure.new({sheet: Support.track(events)})
	figure.stand_at(Vector2i(300, 300), left)
	figure.start(sheet)
	return figure

func _test_figure_events(runner: Node) -> void:
	var figure = _figure([Support.cel(10), Support.cel(20), Support.cel(30), Support.finish()])
	runner.assert_eq([figure.event, figure.fresh], [2, true], "figure A1 starts at event 2, fresh")
	figure.step()
	runner.assert_eq([figure.event, figure.fresh], [2, false], "figure A1 first step only clears fresh")
	figure.step()
	runner.assert_eq(figure.event, 3, "figure one event per step")
	var handled = []
	var commanded = RrsSkillwayFigure.new({Names.SAM_SKILLWAY_WALK: Support.track([Support.code(-500, 1, 7), Support.cel(5)])})
	commanded.command_handler = func(command_x, command_y): handled.append([command_x, command_y]); return 0
	commanded.stand_at(Vector2i(300, 300), false)
	commanded.start(Names.SAM_SKILLWAY_WALK)
	runner.assert_eq([handled, commanded.event], [[[1, 7]], 3], "figure A1 raises a command at once and shows the next cel")
	var lower = _figure([Support.cel(0), Support.code(-4), Support.cel(0, -30)])
	lower.step()
	lower.step()
	lower.step()
	runner.assert_eq([lower.is_standing(), lower.corner.y], [true, 270], "figure -4 stands at the next cel height")
	var ended = _figure([Support.cel(0, 40), Support.finish()])
	ended.step()
	ended.step()
	runner.assert_eq([ended.is_standing(), ended.corner.y], [true, 300], "figure end stands at the old height")
	var walker = _figure([Support.cel(0), Support.cel(10), Support.cel(20), Support.code(-507, 3)])
	for index in 4:
		walker.step()
	var before = walker.shown.position.x
	walker.step()
	runner.assert_eq([walker.event, walker.shown.position.x - before], [4, 10], "figure -507 goes on at x + 1 without a jump")
	var hold = _figure([Support.cel(0), Support.cel(0), Support.code(-507, 3)], false, Names.SAM_SKILLWAY_HOLD_POLE)
	var readiness = []
	for index in 3:
		hold.step()
		readiness.append(hold.ready)
	runner.assert_eq(readiness, [false, false, true], "figure A3 hold is ready on the third step")
	var crouch = _figure([Support.cel(0), Support.code(-505, 4, 5), Support.cel(0), Support.cel(0), Support.finish()], false, Names.SAM_SKILLWAY_CROUCH)
	crouch.down_held = true
	crouch.step()
	crouch.step()
	crouch.step()
	runner.assert_eq([crouch.last_event, crouch.is_standing()], [4, false], "figure crouch stays down while Down is held")
	crouch.down_held = false
	crouch.step()
	runner.assert_eq(crouch.last_event, 5, "figure crouch rises when Down is released")

func _test_figure_places(runner: Node) -> void:
	var figure = RrsSkillwayFigure.new({})
	figure.stand_at(Vector2i(0, 300), true)
	figure.front_to(100)
	runner.assert_eq(figure.corner.x, 100, "figure A5 facing left front to n")
	figure.turn(false)
	figure.front_to(100)
	runner.assert_eq(figure.corner.x, 16, "figure A5 facing right front to n")
	var left = _figure([Support.cel(0), Support.cel(40, 0, 1), Support.finish()], true)
	left.step()
	left.step()
	runner.assert_eq([left.shown.position.x, left.shown.end.x], [284, 344], "figure A7 mirrored right edge follows the offsets")
	left.stand_from_move()
	runner.assert_eq(left.corner.x, 284, "figure A4 facing left stands at the left edge of the last cel")
	var back = _figure([Support.cel(0), Support.cel(-30, 0, 1), Support.finish()])
	back.step()
	back.step()
	back.stand_from_move()
	runner.assert_eq(back.corner.x, 246, "figure A4 facing right behind the start aligns the right edges")
	var forward = _figure([Support.cel(0), Support.cel(40, 0, 1), Support.finish()])
	forward.step()
	forward.step()
	forward.stand_from_move()
	runner.assert_eq(forward.corner.x, 340, "figure A4 facing right ahead keeps the left edge")
	var zero = _figure([Support.cel(0), Support.cel(40, 0, 1)])
	zero.step()
	zero.step()
	zero.front_to(0)
	runner.assert_eq(zero.corner.x, 340, "figure front to 0 counts as not given")
	var standing = RrsSkillwayFigure.new({})
	standing.stand_at(Vector2i(120, 300), false)
	standing.turn(true)
	runner.assert_eq(standing.corner, Vector2i(120, 300), "figure turning keeps the corner")

func _test_walking(runner: Node) -> void:
	var movement = Support.make([])
	var walked_right = Support.counter(movement.walked_right)
	Support.begin(movement)
	Support.hold(movement, "r")
	Support.tick(movement)
	runner.assert_eq([movement.figure.sheet, movement.walking, walked_right.size()], [Names.SAM_SKILLWAY_WALK, true, 1], "walk starts with Right")
	var start_x = movement.sam().position.x
	Support.tick(movement, 3)
	runner.assert_true(movement.sam().position.x > start_x, "walk moves ahead")
	Support.hold(movement, "")
	Support.tick(movement)
	runner.assert_true(movement.figure.is_standing() and not movement.walking, "walk stops when the key is released")
	Support.hold(movement, "l")
	Support.tick(movement)
	runner.assert_eq([movement.figure.faces_left, movement.figure.sheet], [true, Names.SAM_SKILLWAY_WALK], "walk turns to Left")
	Support.hold(movement, "r")
	Support.tick(movement)
	runner.assert_eq([movement.figure.faces_left, movement.figure.sheet], [false, Names.SAM_SKILLWAY_WALK], "walk the other way stands and turns")
	var walled = Support.make([Support.region(Names.SKILLWAY_REGION_WALL_RIGHT, 400, 0, 440, 480)])
	Support.begin(walled)
	Support.hold(walled, "r")
	Support.tick(walled, 40)
	runner.assert_eq([walled.sam().end.x, walled.figure.is_standing()], [400, true], "walk stops with the front on the limit")

func _test_screen_edges(runner: Node) -> void:
	var movement = Support.make([])
	movement.start(Support.HOME, Vector2i(-70, 300), true, 0, false)
	Support.tick(movement)
	runner.assert_eq(movement.picture, Support.HOME, "edge E1 waits for inside")
	var walking = Support.make([])
	Support.begin(walking, 200, 300, true)
	Support.hold(walking, "l")
	Support.tick(walking, 2)
	walking.figure.shift(Vector2i(-270, 0))
	var before = walking.sam().position.x
	Support.tick(walking)
	runner.assert_eq([walking.picture, walking.figure.sheet], [Support.PREVIOUS, Names.SAM_SKILLWAY_WALK], "edge E1 changes picture and keeps walking")
	runner.assert_true(walking.sam().position.x - before > 600, "edge E1 moves him 640 pixels over")
	var near = Support.make([Support.region(Names.SKILLWAY_REGION_OPEN_SIDE, 0, 0, 200, 480)])
	var rooms = Support.counter(near.left_room)
	Support.begin(near, 200, 300, true)
	near.figure.stand_at(Vector2i(-70, 300), true)
	Support.tick(near, 3)
	runner.assert_eq([rooms.size(), near.picture], [1, Support.HOME], "edge E1 open side on the near half ends the room once")
	var far = Support.make([Support.region(Names.SKILLWAY_REGION_OPEN_SIDE, 400, 0, 600, 480)])
	Support.begin(far, 200, 300, true)
	far.figure.stand_at(Vector2i(-70, 300), true)
	Support.tick(far)
	runner.assert_eq(far.picture, Support.PREVIOUS, "edge E1 open side on the far half changes the picture")

func _tick_until(movement: RrsSkillwayMovement, check: Callable, limit: int = 40) -> bool:
	for index in limit:
		Support.tick(movement)
		if check.call():
			return true
	return false

func _walk_until_standing(movement: RrsSkillwayMovement, keys: String, limit: int = 40) -> void:
	Support.hold(movement, keys)
	for index in limit:
		Support.tick(movement)
		if movement.figure.is_standing() and index > 2:
			break

func _test_walking_blocks(runner: Node) -> void:
	var obstacle = Support.make([Support.region(Names.SKILLWAY_REGION_OBSTACLE, 300, 300, 330, 480)])
	Support.begin(obstacle)
	_walk_until_standing(obstacle, "r")
	runner.assert_eq([obstacle.sam().end.x, obstacle.walking], [300, false], "edge E3 region 9 blocks walking")
	var box = Support.make([Support.region(Names.SKILLWAY_REGION_BOX, 300, 380, 400, 480)])
	Support.begin(box)
	_walk_until_standing(box, "r")
	runner.assert_eq(box.sam().end.x, 300, "edge E5 a box stops him")
	var step_down = Support.make([Support.region(Names.SKILLWAY_REGION_BOX, 200, 380, 300, 480)])
	Support.begin(step_down, 150, 242, false, 1)
	Support.hold(step_down, "r")
	var stepped = _tick_until(step_down, func(): return step_down.level == 0)
	runner.assert_true(stepped, "edge E6 steps down where the box ends")
	var leap = Support.make([
		Support.region(Names.SKILLWAY_REGION_OBSTACLE, 300, 300, 330, 480),
		Support.region(Names.SKILLWAY_REGION_BOX_SECOND, 100, 300, 500, 480),
	])
	Support.begin(leap, 100, 300, false, 2)
	Support.hold(leap, "r")
	var leapt = _tick_until(leap, func(): return leap.figure.sheet == Names.SAM_SKILLWAY_LEAP)
	runner.assert_true(leapt, "edge E3 leaps from level 2 where the tops are equal")

func _test_levels(runner: Node) -> void:
	var box = [Support.region(Names.SKILLWAY_REGION_BOX, 150, 380, 300, 480)]
	var up = Support.make(box)
	var heard = Support.sounds(up)
	Support.begin(up)
	Support.hold(up, "u")
	Support.tick(up)
	runner.assert_eq([up.level, up.figure.sheet, up.figure.corner.x, heard], [1, Names.SAM_SKILLWAY_STEP_UP, 66, [Names.SKILLWAY_STEP_SOUND]], "levels L3 up onto 40 with sheet and sound")
	var tall = Support.make(box)
	Support.begin(tall, 100, 300, false, 0, true)
	Support.hold(tall, "u")
	Support.tick(tall)
	runner.assert_eq(tall.figure.sheet, Names.SAM_SKILLWAY_STEP_UP_TALL, "levels L4 tall rooms use the long step")
	var second = Support.make([Support.region(Names.SKILLWAY_REGION_BOX_SECOND, 150, 380, 300, 480)])
	Support.begin(second, 100, 242, false, 1)
	Support.hold(second, "u")
	Support.tick(second)
	runner.assert_eq(second.level, 2, "levels L1 up from 1 onto 41")
	var away = Support.make(box)
	Support.begin(away, 100, 300, true)
	Support.hold(away, "u")
	Support.tick(away)
	runner.assert_eq([away.level, away.figure.sheet], [0, Names.SAM_SKILLWAY_JUMP], "levels L2 not when facing away")
	var lone = Support.make([Support.region(Names.SKILLWAY_REGION_OBSTACLE, 150, 380, 260, 480)])
	Support.begin(lone)
	Support.hold(lone, "u")
	Support.tick(lone)
	runner.assert_eq(lone.level, 0, "levels L5 region 9 needs its box")
	var fronted = Support.make([
		Support.region(Names.SKILLWAY_REGION_OBSTACLE, 150, 380, 260, 480),
		Support.region(Names.SKILLWAY_REGION_BOX, 200, 370, 400, 480),
	])
	Support.begin(fronted)
	Support.hold(fronted, "u")
	Support.tick(fronted)
	runner.assert_eq(fronted.level, 1, "levels L5 region 9 with its box")

func _landing_tracks() -> Dictionary:
	return {Names.SAM_SKILLWAY_LEAP_PIT: Support.track([Support.cel(0), Support.code(-500, 1, Names.SKILLWAY_PROP_LANDING), Support.cel(0), Support.cel(0), Support.cel(0), Support.cel(0), Support.finish()])}

func _test_landing_on_props(runner: Node) -> void:
	var near = Support.make([], [Support.prop(Names.SKILLWAY_PROP_LANDING, 100, 470, 200, 480)], {}, _landing_tracks())
	var heard = Support.sounds(near)
	Support.begin(near)
	near.figure.start(Names.SAM_SKILLWAY_LEAP_PIT)
	var start_x = near.figure.corner.x
	Support.tick(near, 2)
	runner.assert_eq(heard, [Names.SKILLWAY_LANDING_SOUNDS[Names.SKILLWAY_PROP_LANDING]], "landing J2 plays the prop sound")
	runner.assert_eq([near.figure.corner.x - start_x, near.props.is_active(), near.figure.event], [20, true, 4], "landing J2 moves 20 ahead and the track goes on")
	var far = Support.make([], [Support.prop(Names.SKILLWAY_PROP_LANDING, 100, 500, 200, 510)], {}, _landing_tracks())
	var quiet = Support.sounds(far)
	Support.begin(far)
	far.figure.start(Names.SAM_SKILLWAY_LEAP_PIT)
	start_x = far.figure.corner.x
	Support.tick(far, 2)
	runner.assert_eq([quiet, far.figure.corner.x - start_x, far.figure.event], [[], 30, 7], "landing J3 jumps 4 events and moves 30 ahead")
	var jump = Support.make([], [Support.prop(Names.SKILLWAY_PROP_LANDING, 100, 300, 200, 480)], {}, {
		Names.SAM_SKILLWAY_JUMP: Support.track([Support.cel(0), Support.code(-500, 1, Names.SKILLWAY_PROP_LANDING), Support.cel(0), Support.finish()]),
	})
	Support.begin(jump)
	jump.figure.start(Names.SAM_SKILLWAY_JUMP)
	Support.tick(jump, 2)
	runner.assert_true(not jump.props.is_active(), "landing J1 a jump from the floor starts no prop")

func _up_case(regions: Array, level: int = 0, keys: String = "u", left: bool = false, top: int = 300) -> RrsSkillwayMovement:
	var movement = Support.make(regions)
	Support.begin(movement, 100, top, left, level)
	Support.hold(movement, keys)
	Support.tick(movement)
	return movement

func _test_up_list(runner: Node) -> void:
	var rope = _up_case([Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 480)])
	runner.assert_eq([rope.figure.sheet, rope.mode, rope.kind, rope.figure.corner], [Names.SAM_SKILLWAY_ENTER_ROPE, RrsSkillwayMovement.Mode.CLIMB, RrsSkillwayMovement.Kind.ROPE, Vector2i(60, 300)], "up U2 grabs a rope")
	var wide = _up_case([Support.region(Names.SKILLWAY_REGION_ROPE_WIDE, 120, 0, 160, 480), Support.region(Names.SKILLWAY_REGION_ROPE, 120, 0, 160, 480)])
	runner.assert_eq(wide.kind, RrsSkillwayMovement.Kind.WIDE_ROPE, "up U2 prefers 45 over 10")
	var pole = _up_case([Support.region(Names.SKILLWAY_REGION_POLE_STANDING, 120, 0, 160, 480)], 0, "u", true)
	runner.assert_eq([pole.figure.sheet, pole.kind, pole.figure.corner.x], [Names.SAM_SKILLWAY_ENTER_POLE, RrsSkillwayMovement.Kind.POLE, 150], "up U3 grabs a pole")
	var door = _up_case([Support.region(Names.SKILLWAY_REGION_DOOR_UP, 120, 0, 160, 480)])
	runner.assert_eq([door.figure.sheet, door.way_out], [Names.SAM_SKILLWAY_DOOR_OPEN, Names.SKILLWAY_REGION_DOOR_UP], "up U5 door")
	var hang = _up_case([Support.region(Names.SKILLWAY_REGION_BOX_SECOND, 100, 200, 300, 350)], 1, "u", false, 242)
	runner.assert_eq([hang.figure.sheet, hang.mode], [Names.SAM_SKILLWAY_HANG_ON, RrsSkillwayMovement.Mode.BARS], "up U7 hang on")
	var slide = _up_case([Support.region(Names.SKILLWAY_REGION_SLIDE_HOOK, 100, 300, 300, 480)], 2)
	runner.assert_eq([slide.figure.sheet, slide.figure.faces_left, slide.mode], [Names.SAM_SKILLWAY_SLIDE, true, RrsSkillwayMovement.Mode.RIDE], "up U8 slide")
	var stretch = _up_case([Support.region(Names.SKILLWAY_REGION_NO_LEAP, 100, 300, 300, 480)])
	runner.assert_eq(stretch.figure.sheet, Names.SAM_SKILLWAY_REACH_FLOOR, "up U9 region 7 stretches")
	var jump = _up_case([])
	runner.assert_eq(jump.figure.sheet, Names.SAM_SKILLWAY_JUMP, "up U10 nothing held jumps")
	var leap = _up_case([], 0, "ur")
	runner.assert_eq([leap.figure.sheet, leap.figure.faces_left], [Names.SAM_SKILLWAY_LEAP, false], "up U10 one side held leaps")
	var pit = _up_case([Support.region(Names.SKILLWAY_REGION_PIT, 400, 440, 500, 480)], 0, "ur")
	runner.assert_eq(pit.figure.sheet, Names.SAM_SKILLWAY_WALK, "up U10 a pit in the picture walks instead")
	var upper = _up_case([Support.region(Names.SKILLWAY_REGION_BOX, 0, 380, 600, 480)], 1, "ur", false, 242)
	runner.assert_eq(upper.figure.sheet, Names.SAM_SKILLWAY_WALK, "up U10 on level 1 walks instead")
