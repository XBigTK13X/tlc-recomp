class_name RrfCharacter
extends RefCounted

const NO_POSE = RrfCharacterSheet.NO_POSE
const HIDDEN_FRAME = RrfCharacterSheet.HIDDEN_FRAME
const BLINK_FRAME = 0
const BLINK_CHOICES = 60
const BLINK_SITE = "blink"
const ONE_FRAME_BLINK_SITE = "one_frame_blink"
const BLINK_PAUSE_MILLISECONDS = 1000
const TICK_MILLISECONDS = 100

var sheet: RrfCharacterSheet = null
var pose = NO_POSE
var part_actors: Array[TlcActor] = []
var shown_frames: Array[int] = []
var _screen: TlcScreen = null
var _milliseconds_since_blink = BLINK_PAUSE_MILLISECONDS

static func create(screen: TlcScreen, character_sheet: RrfCharacterSheet, layer: int) -> RrfCharacter:
	var character = RrfCharacter.new()
	character.sheet = character_sheet
	character._screen = screen
	character.part_actors.resize(character_sheet.part_count())
	character.shown_frames.resize(character_sheet.part_count())
	character.shown_frames.fill(HIDDEN_FRAME)
	for part_index in character._back_to_front():
		var actor = TlcActor.new()
		actor.name = character_sheet.part_names[part_index].validate_node_name()
		actor.load_sheet(character_sheet.animation)
		screen.add_actor(actor, layer + character_sheet.part_layers[part_index])
		character.part_actors[part_index] = actor
		character._show_part(part_index, HIDDEN_FRAME)
	return character

func set_layer(layer: int) -> void:
	for part_index in _back_to_front():
		part_actors[part_index].layer = _screen.layer_base + layer + sheet.part_layers[part_index]

func show_pose(new_pose: int) -> void:
	pose = new_pose
	for part_index in sheet.part_count():
		_show_part(part_index, 0)

func rest(new_pose: int) -> void:
	pose = new_pose
	for part_index in sheet.part_count():
		_show_part(part_index, sheet.rest_frame(pose, part_index))

func hide() -> void:
	show_pose(NO_POSE)

func show_part_frame(part_index: int, frame: int) -> void:
	_show_part(part_index, frame)

func show_track_frame(track: RrfTrack, frame_index: int) -> void:
	pose = track.pose_at(frame_index)
	for part_index in sheet.part_count():
		_show_part(part_index, track.part_frame_at(part_index, frame_index))

func tick(random_pick: RrfRandomPick, is_speaking: bool = false) -> void:
	_milliseconds_since_blink += TICK_MILLISECONDS
	if is_speaking:
		return
	var may_blink = _milliseconds_since_blink >= BLINK_PAUSE_MILLISECONDS
	for part_index in sheet.part_count():
		if sheet.is_eyes(part_index) and sheet.frame_count(pose, part_index) > 0:
			_step_eyes(part_index, may_blink, random_pick)

func release() -> void:
	for actor in part_actors:
		if is_instance_valid(actor):
			_screen.release_actor(actor)
	part_actors.clear()

func _step_eyes(part_index: int, may_blink: bool, random_pick: RrfRandomPick) -> void:
	var open_frame = sheet.rest_frame(pose, part_index)
	if shown_frames[part_index] == BLINK_FRAME:
		_show_part(part_index, open_frame)
	elif may_blink and shown_frames[part_index] == open_frame:
		var site = ONE_FRAME_BLINK_SITE if open_frame == HIDDEN_FRAME else BLINK_SITE
		if random_pick.pick(site, BLINK_CHOICES) == 0:
			_show_part(part_index, BLINK_FRAME)
			_milliseconds_since_blink = 0

func _show_part(part_index: int, frame: int) -> void:
	var is_shown = sheet.has_frame(pose, part_index, frame)
	shown_frames[part_index] = frame if is_shown else HIDDEN_FRAME
	if is_shown:
		part_actors[part_index].show_frame(sheet.track_index(pose, part_index), frame)
	else:
		part_actors[part_index].show_frame(0, HIDDEN_FRAME)

func _back_to_front() -> Array:
	var order = range(sheet.part_count())
	if _screen.stage.newer_underneath_on_equal_layer:
		order.reverse()
	return order
