class_name RrfProgressClockScreen
extends RrfScreen

enum State { ENTRY_VOICE, WAITING, CLICK_VOICE, OVERLAY, LEAVING }

const SCREEN_NAME = "progress_clock"
const HUB_SCREEN = "hub"
const OPTIONS_SCREEN = "options"
const PICTURE_SCREEN = "progress_picture"
const EXIT_SPOT = "exit"
const SPEAKER_SPOT = "speaker"
const PICTURE_SPOT = "picture"
const MARKS_SPOT = "marks"
const ACTION_SPOTS = [SPEAKER_SPOT, PICTURE_SPOT, MARKS_SPOT]
const PRESS_BUTTONS = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const FIRST_PRINTABLE = 0x20
const ENTRY_SITE = "clock_entry_"
const CLICK_SITE = "clock_click_"
const EARLY_VOICES = "early_voices"
const LATE_VOICES = "late_voices"

var state = State.WAITING
var marks: RrfProgressMarks = null
var speaker: RrfCharacter = null
var queue: RrfClipQueue = null
var voice_key = ""
var music_handle = TlcSoundPool.NO_HANDLE
var is_locked = false
var _table: Dictionary = {}
var _pool: TlcSoundPool = null

func enter() -> void:
	_table = words().progress_clock()
	show_scene(RrfAssets.CLOCK_PALETTE, RrfAssets.CLOCK_BACKGROUND)
	marks = RrfProgressMarks.create(stage.pack)
	for row in _table.clock_marks:
		marks.add(row.activity, str(row.animation), range(session().rounds(row.activity)))
	marks.stamp(stage)
	speaker = RrfCharacter.create(self, RrfCharacterSheet.from_pack(stage.pack, RrfAssets.CLOCK_SPEAKER_SHEET), RrfAssets.CLOCK_SPEAKER_LAYER)
	_rest_speaker()
	hotspots.add_predicate(MARKS_SPOT, full_screen(), func(point): return marks.activity_at(point) != "")
	hotspots.add_rect(EXIT_SPOT, RrfAssets.CLOCK_EXIT_RECT)
	hotspots.add_rect(SPEAKER_SPOT, RrfAssets.CLOCK_SPEAKER_RECT)
	hotspots.add_rect(PICTURE_SPOT, RrfAssets.CLOCK_PICTURE_BUTTON_RECT)
	_pool = module.host.use_sound_pool()
	_pool.set_voice_count(RrfAssets.HUB_VOICE_COUNT)
	_pool.priority_interrupts = true
	queue = RrfClipQueue.create(self, _pool)
	_start_music()
	_greet()
	refresh_cursor()

func exit() -> void:
	queue.clear()
	_pool.stop_all()

func on_tick() -> void:
	super()
	if state == State.LEAVING or state == State.OVERLAY:
		return
	queue.tick()
	if queue.is_busy():
		return
	if state == State.WAITING:
		speaker.tick(module.random_pick)
	else:
		_finish_voice()

func cursor_at(point: Vector2i) -> int:
	var spot = hotspots.spot_at(Vector2(point))
	if spot == EXIT_SPOT:
		return RrfAssets.CLOCK_EXIT_CURSOR
	if state == State.WAITING and ACTION_SPOTS.has(spot):
		return RrfAssets.CursorNumber.POINTING
	return RrfAssets.CursorNumber.ARROW

func is_waiting() -> bool:
	return state == State.WAITING

func on_pointer(event: InputEventMouse) -> bool:
	super(event)
	var button = event as InputEventMouseButton
	if button != null and button.pressed and PRESS_BUTTONS.has(button.button_index):
		_click(hotspots.spot_at(Vector2(pointer_position)), pointer_position)
	return true

func can_toggle_options() -> bool:
	return super() and not is_locked and state != State.LEAVING

func on_key_event(event: InputEventKey) -> bool:
	restart_idle()
	if event.echo:
		return true
	if event.ctrl_pressed:
		if event.keycode == KEY_P and _interrupt():
			_open_options()
	elif event.keycode == KEY_ESCAPE:
		handle_back()
	elif event.unicode >= FIRST_PRINTABLE or (event.keycode >= KEY_SPACE and event.keycode <= KEY_ASCIITILDE):
		_interrupt()
	return true

func handle_back() -> void:
	if state != State.OVERLAY and state != State.LEAVING:
		_leave()

func resumed_from_overlay() -> void:
	state = State.WAITING
	_start_music()
	restart_idle()
	refresh_cursor()

func _click(spot: String, point: Vector2i) -> void:
	if state == State.LEAVING or state == State.OVERLAY:
		return
	if spot == EXIT_SPOT:
		_leave()
		return
	if not _interrupt():
		return
	match spot:
		SPEAKER_SPOT:
			_say_progress(CLICK_SITE)
		PICTURE_SPOT:
			module.show_screen(PICTURE_SCREEN)
		MARKS_SPOT:
			_say_mark(marks.activity_at(point))
	refresh_cursor()

func _interrupt() -> bool:
	if is_locked or state == State.LEAVING or state == State.OVERLAY:
		return false
	if state != State.WAITING:
		_finish_voice()
	return true

func _greet() -> void:
	var total = session().total_rounds()
	if total == 0:
		_say(str(_table.empty_voice), State.ENTRY_VOICE)
	elif session().is_first_visit(SCREEN_NAME):
		is_locked = true
		_say(str(_table.first_visit_voice), State.ENTRY_VOICE)
	else:
		_say_progress(ENTRY_SITE, State.ENTRY_VOICE)

func _say_progress(site: String, next_state: State = State.CLICK_VOICE) -> void:
	var run = EARLY_VOICES if session().total_rounds() < int(_table.halfway_rounds) else LATE_VOICES
	var voices: Array = _table[run]
	_say(str(voices[pick(site + run, voices.size())]), next_state)

func _say_mark(activity: String) -> void:
	for row in _table.clock_marks:
		if row.activity == activity:
			_say(str(row.voice), State.CLICK_VOICE)

func _say(key: String, next_state: State) -> void:
	voice_key = key
	state = next_state
	queue.clear()
	queue.add_clip(module.clips().clip(key), speaker)
	queue.start_next()

func _finish_voice() -> void:
	var was_entry = state == State.ENTRY_VOICE
	queue.clear()
	_rest_speaker()
	state = State.WAITING
	is_locked = false
	if was_entry and session().total_rounds() > 0:
		session().clear_first_visit(SCREEN_NAME)
	refresh_cursor()

func _rest_speaker() -> void:
	speaker.show_track_frame(module.clips().clip(RrfAssets.CLOCK_SPEAKER_REST_TRACK).track, 0)

func _start_music() -> void:
	music_handle = _pool.play(str(_table.music), TlcSoundChannel.Category.EFFECT, 0.0, true, RrfAssets.CLOCK_MUSIC_PRIORITY)

func _open_options() -> void:
	state = State.OVERLAY
	_pool.stop_all()
	refresh_cursor()
	module.show_screen(OPTIONS_SCREEN)

func _leave() -> void:
	state = State.LEAVING
	queue.clear()
	_pool.stop_all()
	if session().has_active():
		session().save()
	module.show_screen(HUB_SCREEN)
