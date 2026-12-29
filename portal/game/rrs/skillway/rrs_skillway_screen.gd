class_name RrsSkillwayScreen
extends RrsScreen

const STEP_MILLISECONDS = 83
const REACH = "reach"

var table: Dictionary = {}
var place = 0
var place_row: Dictionary = {}
var room = 0
var room_row: Dictionary = {}
var has_left = false
var movement: RrsSkillwayMovement = null
var board: RrsSkillwayBoard = null
var walker: RrsSkillwayWalker = null
var round_state: RrsSkillwayRound = null
var step_timer: TlcStepTimer = null
var talker: RrsSkillwayTalker = null
var bonus: RrsSkillwayBonus = null
var is_closed = false

func enter() -> void:
	table = words().table(RrsAssets.TABLE_SKILLWAY)
	var record = session().record()
	place = int(record.skillway)
	place_row = table.places[place]
	room = int(place_row.room)
	room_row = table.rooms[room]
	var rule: Dictionary = room_row.rules[int(record.skillway_sets[room])]
	round_state = RrsSkillwayRound.new(RrsSkillwayRules.deal(int(room_row.tile_count), session().random))
	stage.draws_cels_past_edges = true
	score_plate = RrsScorePlate.create(self, RrsScorePlate.Kind.ACTIVITY, 0, RrsAssets.SKILLWAY_PLATE_LAYER)
	board = RrsSkillwayBoard.create(self, RrsAssets.SKILLWAY_PICTURE_PREFIX % (room + 1), str(rule.tiles), round_state)
	walker = RrsSkillwayWalker.create(self, board)
	movement = RrsSkillwayMovement.new(walker.tracks, board.movement_pictures())
	_connect_movement()
	var start_picture = int(str(place_row.start_composition).get_slice(":", 1))
	var levels = int(place_row.levels_up)
	var corner = Vector2i(RrsAssets.SKILLWAY_START_X + int(RrsAssets.SKILLWAY_START_SHIFTS.get(room, 0)), RrsSkillwayMovement.START_GROUND - RrsSkillwayMovement.LEVEL_HEIGHT * levels)
	movement.start(start_picture, corner, bool(place_row.faces_left), levels, RrsAssets.SKILLWAY_TALL_STEP_ROOMS.has(room))
	walker.refresh(movement)
	talker = RrsSkillwayTalker.create(self, table, rule.lines, str(place_row.music), movement, walker.sam)
	bonus = RrsSkillwayBonus.create(self, place, table.bonus_sheets)
	build_pad()
	held_controls.pressed.connect(_on_control_pressed)
	held_controls.released.connect(_on_control_released)
	step_timer = TlcStepTimer.create(STEP_MILLISECONDS)

func build_pad() -> void:
	RrsSkillwayPad.rebuild(self, REACH)

func exit() -> void:
	has_left = true
	talker.stop()
	if not is_closed:
		is_closed = true
		RrsSkillwayReward.close(session(), table)
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)
	movement.release()
	stage.draws_cels_past_edges = false

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	if not is_top_screen():
		return
	talker.resume()
	talker.advance(milliseconds)
	if step_timer.advance(milliseconds):
		step()

func step() -> void:
	movement.set_held(held_controls.is_held(RrsWorldPad.LEFT), held_controls.is_held(RrsWorldPad.RIGHT), held_controls.is_held(RrsWorldPad.UP), held_controls.is_held(RrsWorldPad.DOWN))
	movement.step(board.tile_near)
	if has_left:
		return
	for _sound in bonus.step():
		play_sound(RrsAssets.SKILLWAY_BONUS_FLIES_SOUND)
	talker.step(held_controls.is_held(RrsWorldPad.LEFT) or held_controls.is_held(RrsWorldPad.RIGHT) or held_controls.is_held(RrsWorldPad.UP) or held_controls.is_held(RrsWorldPad.DOWN))
	walker.sam.talking = talker.is_talking()
	walker.refresh(movement)

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if frozen and talker != null:
		talker.suspend()

func play_sound(key: String, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT, loop: bool = false) -> int:
	if not is_top_screen():
		return -1
	return super(key, category, loop)

func allows_bezel() -> bool:
	return not has_left and session().has_active()

func allows_options() -> bool:
	return allows_bezel()

func allows_quit_question() -> bool:
	return allows_bezel()

func handle_back() -> void:
	if not has_left:
		super()

func on_key_event(event: InputEventKey) -> bool:
	if event.echo or has_left:
		return true
	if shell_key(event):
		return true
	talker.key_pressed()
	if event.keycode == KEY_F1:
		talker.skip_wait()
	return true

func zone_at(point: Vector2i) -> String:
	var zone = super(point)
	if zone == "" and movement.figure.bounds().has_point(point):
		return "sam"
	return "stick" if zone == "" and RrsSkillwayPad.stick_covers(point) else zone

func on_pointer(event: InputEventMouse) -> bool:
	if has_left:
		return true
	if shell_pointer(event):
		return true
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		talker.clicked(movement.figure.bounds().has_point(Vector2i(button.position)))
	return true

func on_key_released(_keycode: Key) -> void:
	if not has_left:
		movement.release_any()

func _connect_movement() -> void:
	movement.picture_changed.connect(_on_picture_changed)
	movement.reached.connect(_on_reached)
	movement.sound.connect(_on_movement_sound)
	movement.left_room.connect(_on_left_room)

func _on_control_pressed(control_name: String) -> void:
	if has_left:
		return
	talker.key_pressed()
	if control_name == REACH:
		movement.press_reach()

func _on_control_released(_control_name: String) -> void:
	if not has_left:
		movement.release_any()

func _on_picture_changed(picture: int) -> void:
	if bonus != null:
		bonus.change_picture()
	board.build(picture)
	walker.adopt_picture(movement)

func _on_movement_sound(sound_key: String) -> void:
	play_sound(sound_key)

func _on_reached(rectangle: Rect2i, event_y: int, faces_left: bool, reaches_right: bool) -> void:
	var area = RrsSkillwayRules.reach_rectangle(rectangle, event_y, faces_left, reaches_right)
	if bonus.hits(area):
		if bonus.catch_piece():
			round_state.catch_bonus()
			play_sound(RrsAssets.SKILLWAY_TILE_RIGHT_SOUND)
			score_plate.set_value(round_state.earned)
		return
	var points = board.take(area)
	if points == 0:
		return
	var handle = play_sound(RrsAssets.SKILLWAY_TILE_RIGHT_SOUND if points > 0 else RrsAssets.SKILLWAY_TILE_WRONG_SOUND)
	score_plate.set_value(round_state.earned)
	if points > 0:
		talker.request_praise(handle)

func _on_left_room() -> void:
	if has_left:
		return
	has_left = true
	RrsSkillwayReward.finish(session(), round_state)
	module.replace_screen(RrsModule.PROGRESS_SCREEN)
