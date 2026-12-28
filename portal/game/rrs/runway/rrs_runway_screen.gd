class_name RrsRunwayScreen
extends RrsScreen

const SILENT_KEYS = [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]
const ENDING_KINDS = {
	RrsRunwayCourse.Outcome.FINISHED: RrsRunwayEnding.Kind.FINISHED,
	RrsRunwayCourse.Outcome.FELL: RrsRunwayEnding.Kind.FALL,
	RrsRunwayCourse.Outcome.OUT_OF_LIVES: RrsRunwayEnding.Kind.OUT_OF_LIVES,
}

var run = 0
var run_row: Dictionary = {}
var part_row: Dictionary = {}
var fall_lines: Array = []
var course: RrsRunwayCourse = null
var runner: RrsRunwayRunner = null
var ending: RrsRunwayEnding = null
var board: RrsRunwayBoard = null
var figure: RrsRunwayFigure = null
var step_timer: TlcStepTimer = null
var road_event = -1
var has_left = false
var _music: TlcMusicPlayer = null
var _finale: RrsRunwayFinale = null
var _tapped: Dictionary = {}

func enter() -> void:
	var table: Dictionary = words().table(RrsAssets.TABLE_RUNWAY)
	var record = session().record()
	run = int(record.runway)
	if run < 0 or run > RrsProgress.LAST_RUNWAY:
		run = 0
		record.runway = run
	run_row = table.runs[run]
	part_row = table.parts[RrsRunwayRules.part_of(run)]
	fall_lines = table.fall_lines
	show_scene(str(part_row.palette), str(part_row.background))
	stage.draws_cels_past_edges = true
	var deck = RrsRunwayDeck.new(run_row, int(part_row.length), session().random)
	course = RrsRunwayCourse.new(deck, int(part_row.gap))
	runner = RrsRunwayRunner.new()
	board = RrsRunwayBoard.create(self, str(part_row.road), table.pictures)
	figure = RrsRunwayFigure.create(self)
	score_plate = RrsScorePlate.create(self, RrsScorePlate.Kind.ACTIVITY, 0, RrsAssets.RUNWAY_PLATE_LAYER)
	build_pad(DisplayServer.is_touchscreen_available())
	held_controls.pressed.connect(_on_control_pressed)
	step_timer = TlcStepTimer.create(RrsRunwayRules.step_milliseconds(run_row))
	_start_music()

func build_pad(shown: bool) -> void:
	RrsRunwayPad.rebuild(self, shown)

func exit() -> void:
	has_left = true
	_music.stop()
	_music.seamless_loops = false
	for sound_key in module.sound_handles.keys():
		stop_sound_key(sound_key)
	stage.draws_cels_past_edges = false

func on_advance(milliseconds: int) -> void:
	if has_left or not is_top_screen():
		return
	if step_timer.advance(milliseconds):
		step()

func step() -> void:
	if ending == null:
		_step_run()
	else:
		_step_ending()

func set_frozen(frozen: bool) -> void:
	super(frozen)
	show_pad(not frozen)
	if frozen:
		_tapped.clear()

func allows_quit_question() -> bool:
	return not has_left and session().has_active()

func handle_back() -> void:
	if not has_left:
		super()

func on_key_event(event: InputEventKey) -> bool:
	if not has_left and not shell_key(event) and event.pressed and not event.echo and not event.keycode in SILENT_KEYS:
		_skip_tune()
	return true

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if not has_left and button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_skip_tune()
	return true

func _on_control_pressed(control_name: String) -> void:
	_tapped[control_name] = true
	if not has_left:
		_skip_tune()

func _skip_tune() -> void:
	if _finale != null:
		_finale.skip()

func _takes(control_name: String) -> bool:
	return held_controls.is_held(control_name) or _tapped.has(control_name)

func _start_music() -> void:
	_music = module.host.use_music_player()
	_music.stop()
	_music.seamless_loops = true
	_music.play(str(part_row.music), true)
	module.apply_music()

func _step_run() -> void:
	road_event = (road_event + 1) % RrsAssets.RUNWAY_ROAD_EVENT_COUNT
	board.show_road(road_event)
	var stumbles = runner.step(_takes(RrsWorldPad.LEFT), _takes(RrsWorldPad.RIGHT), _takes(RrsWorldPad.UP))
	_tapped.clear()
	if stumbles:
		play_sound(RrsAssets.RUNWAY_STUMBLE_SOUND)
	figure.show_running(runner.lane, runner.event)
	var outcomes = course.step(runner)
	board.show_objects(course.slots)
	board.show_lives(course.lives)
	for outcome in outcomes:
		_apply(outcome.outcome)

func _apply(outcome: RrsRunwayCourse.Outcome) -> void:
	match outcome:
		RrsRunwayCourse.Outcome.HIT:
			play_sound(RrsAssets.RUNWAY_HIT_SOUND)
		RrsRunwayCourse.Outcome.FITTED:
			score_plate.set_value(course.earned)
			play_sound(RrsAssets.RUNWAY_FITS_SOUND)
		RrsRunwayCourse.Outcome.LIFE_LOST:
			play_sound(RrsAssets.RUNWAY_LIFE_SOUND)
	if ENDING_KINDS.has(outcome):
		_end_run(ENDING_KINDS[outcome])

func _end_run(kind: RrsRunwayEnding.Kind) -> void:
	for sound_key in [RrsAssets.RUNWAY_FITS_SOUND, RrsAssets.RUNWAY_HIT_SOUND, RrsAssets.RUNWAY_STUMBLE_SOUND, RrsAssets.RUNWAY_LIFE_SOUND]:
		stop_sound_key(sound_key)
	ending = RrsRunwayEnding.new(kind)
	figure.begin_ending(kind)
	_finale = RrsRunwayFinale.create(self, ending, fall_lines)

func _step_ending() -> void:
	var is_over = _finale.step()
	figure.show_ending(ending.event)
	if is_over:
		has_left = true
		RrsRunwayReward.finish(session(), course)
		module.replace_screen(RrsModule.PROGRESS_SCREEN)
