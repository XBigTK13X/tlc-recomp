class_name Rr2DanceTroupe
extends RefCounted

enum Pose { NONE, WAITING, SELECTED, JUMP, SLIDE, PLACED, HAPPY }

var screen: Rr2DanceScreen = null
var actors: Array[TlcActor] = []
var dancing: Array[TlcActor] = []
var poses: Array[Pose] = []
var _columns: Array[int] = []

static func create(owner_screen: Rr2DanceScreen) -> Rr2DanceTroupe:
	var troupe = Rr2DanceTroupe.new()
	troupe.screen = owner_screen
	return troupe

func deal() -> void:
	_release(actors)
	_release(dancing)
	poses.clear()
	_columns.clear()
	for dancer in screen.rules.dancers:
		actors.append(screen.create_actor(Rr2Assets.DANCE_DANCERS[dancer.kind], Rr2Assets.DANCE_DANCER_LAYER))
		poses.append(Pose.NONE)
		_columns.append(dancer.column)
	refresh()

func refresh() -> void:
	for ii in actors.size():
		var dancer = screen.rules.dancers[ii]
		var pose = _wanted_pose(ii)
		if pose == poses[ii] and dancer.column == _columns[ii]:
			continue
		_strike(ii, pose)

func cheer() -> void:
	for ii in actors.size():
		if screen.rules.dancers[ii].place == Rr2Dancer.Place.FLOOR:
			_strike(ii, Pose.HAPPY)

func start_dancing(dance: int) -> void:
	for ii in actors.size():
		var dancer = screen.rules.dancers[ii]
		actors[ii].hide_actor()
		var performer = screen.create_placed_actor(Rr2Assets.DANCE_DANCING[dance][dancer.kind], Rr2Assets.DANCE_DANCER_LAYER, Rr2Assets.DANCE_STAGE_POSITIONS[dancer.kind][dancer.column])
		performer.play(Rr2Assets.SheetTrack.FIRST)
		dancing.append(performer)

func is_dance_over() -> bool:
	return dancing.all(func(performer): return performer.state == TlcActor.ActorState.HELD)

func _wanted_pose(index: int) -> Pose:
	var dancer = screen.rules.dancers[index]
	var column_changed = dancer.column != _columns[index]
	if dancer.place == Rr2Dancer.Place.BALE:
		return Pose.SELECTED if index == screen.rules.selected else Pose.WAITING
	if dancer.place == Rr2Dancer.Place.FLOOR:
		return Pose.HAPPY if poses[index] == Pose.HAPPY and not column_changed else Pose.PLACED
	if poses[index] == Pose.JUMP and not column_changed:
		return Pose.JUMP
	return Pose.SLIDE if poses[index] == Pose.JUMP or poses[index] == Pose.SLIDE else Pose.JUMP

func _strike(index: int, pose: Pose) -> void:
	var dancer = screen.rules.dancers[index]
	var actor = actors[index]
	var floor_position: Vector2i = Rr2Assets.DANCE_STAGE_POSITIONS[dancer.kind][dancer.column] + Rr2Assets.DANCE_FLOOR_DROP
	var track = Rr2Assets.DANCE_PLACED_TRACK
	var base_position = floor_position
	match pose:
		Pose.WAITING:
			base_position = Rr2Assets.DANCE_BALE_POSITIONS[dancer.kind][dancer.column]
			track = Rr2Assets.DANCE_WAITING_TRACKS[index]
		Pose.SELECTED:
			base_position = Rr2Assets.DANCE_UP_POSITIONS[dancer.kind][dancer.column]
			track = Rr2Assets.DANCE_SELECTED_TRACK
		Pose.JUMP:
			base_position = Rr2Assets.DANCE_UP_POSITIONS[dancer.kind][dancer.column]
			track = Rr2Assets.DANCE_JUMP_TRACK
		Pose.HAPPY:
			track = Rr2Assets.DANCE_HAPPY_TRACK
	poses[index] = pose
	_columns[index] = dancer.column
	actor.set_base_position(base_position)
	actor.play(track)

func _release(released: Array[TlcActor]) -> void:
	for actor in released:
		screen.release_actor(actor)
	released.clear()
