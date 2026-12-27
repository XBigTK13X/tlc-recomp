class_name RrkCampClockScreen
extends RrkCampScreen

enum State { INTRO, ASKING, WAITING, RIGHT, WRONG, RECAP, CHEER }

const BACK_SPOT = "back"
const CLOCK_SPOT = "clock"
const SPEAKER_SPOT = "speaker"
const PICTURE_SPOTS = ["picture_left", "picture_middle", "picture_right"]
const PICTURE_POSITIONS = [Vector2i(14, 56), Vector2i(223, 56), Vector2i(432, 56)]
const PICTURE_SIZE = Vector2i(195, 197)
const CLOCK_REGION = Rect2i(250, 280, 145, 155)
const FIXTURE_LAYER = 6
const PICTURE_LAYER = 5
const SPEAKER_LAYER = 10
const SPIN_SEQUENCE = "Spin"
const GO_SEQUENCE = "Go"
const HOUR_SEQUENCE = "Hour"
const START_HOUR = 7
const PATH_SCREEN = "entrance"

var path = 1
var rules: RrkCampClockRules = null
var talker: RrkCampClockTalker = null
var dial: RrkAnimationPlayer = null
var speaker: RrkAnimationPlayer = null
var back: RrkAnimationPlayer = null
var pictures: Array = []
var shown_sets: Array[int] = []
var rng = RandomNumberGenerator.new()
var state: State = State.INTRO
var locked = true
var leaving = false
var pictures_enabled = false
var intro_handle = TlcSoundPool.NO_HANDLE
var recap_index = -1
var dial_target = ""

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	rules = RrkCampClockRules.create(words().table(RrkAssets.TABLE_CAMP_CLOCK), rng)
	show_scene(RrkAssets.P1_CLOCK_BACKGROUND, RrkAssets.P1_CLOCK_BACKGROUND)
	speaker = load_sheet(RrkAssets.P1_CLOCK_SPEAKER, SPEAKER_LAYER)
	dial = load_sheet(RrkAssets.P1_CLOCK_DIAL, FIXTURE_LAYER)
	back = load_sheet(RrkAssets.P1_CLOCK_BACK, FIXTURE_LAYER)
	talker = RrkCampClockTalker.new(self, speaker)
	dial.sequence_finished.connect(_on_dial_finished)
	dial.play_sequence(HOUR_SEQUENCE + str(START_HOUR))
	for ii in PICTURE_SPOTS.size():
		hotspots.add_rect(PICTURE_SPOTS[ii], Rect2i(PICTURE_POSITIONS[ii], PICTURE_SIZE))
	hotspots.add_rect(CLOCK_SPOT, CLOCK_REGION)
	hotspots.add_rect(SPEAKER_SPOT, _cel_rect(speaker))
	hotspots.add_rect(BACK_SPOT, _cel_rect(back))
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_EAST
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	_start_intro()

func exit() -> void:
	session().save()
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if talker != null:
		talker.stop()
	if pool != null:
		pool.stop_all()
	free_players()
	pictures.clear()
	talker = null
	dial = null
	speaker = null
	back = null

func handle_back() -> void:
	_leave()

func on_hotspot(spot_name: String) -> void:
	if locked or leaving or talker == null:
		return
	match spot_name:
		BACK_SPOT:
			_leave()
		CLOCK_SPOT, SPEAKER_SPOT:
			if (state == State.ASKING or state == State.WAITING) and not talker.active:
				_ask()
		_:
			_pick(PICTURE_SPOTS.find(spot_name))

func _start_intro() -> void:
	state = State.INTRO
	if session().scene_e_intro_played(path):
		_set_locked(false)
		talker.say(RrkAssets.P1_CLOCK_INTRO_AGAIN_SOUND, _next_story)
		return
	session().mark_scene_e_intro_played(path)
	_set_locked(true)
	intro_handle = play_clip(RrkAssets.P1_CLOCK_INTRO_SOUND)
	if not pool.is_active(intro_handle):
		_next_story()

func _next_story() -> void:
	rules.new_story()
	_deal()

func _deal() -> void:
	rules.new_round()
	_show_pictures(rules.choices())
	pictures_enabled = true
	_spin(rules.hour())
	_ask()

func _ask() -> void:
	state = State.ASKING
	_set_locked(true)
	talker.say(RrkAssets.clock_hour_questions(rules.hour())[0], _ask_again)

func _ask_again() -> void:
	_set_locked(false)
	talker.say(RrkAssets.clock_hour_questions(rules.hour())[1], _await_answer)

func _await_answer() -> void:
	state = State.WAITING

func _pick(picture_index: int) -> void:
	if picture_index < 0 or not pictures_enabled or picture_index >= shown_sets.size():
		return
	var set_number = shown_sets[picture_index]
	var table: Dictionary = words().table(RrkAssets.TABLE_CAMP_CLOCK)
	var outcome = rules.choose(set_number)
	if outcome == RrkCampClockRules.Outcome.IGNORED:
		return
	if outcome == RrkCampClockRules.Outcome.WRONG:
		state = State.WRONG
		talker.say(table.wrong_clips[set_number - 1], _await_answer)
		return
	state = State.RIGHT
	pictures_enabled = false
	pictures[picture_index].play_sequence(GO_SEQUENCE)
	var follow = _start_recap if outcome == RrkCampClockRules.Outcome.STORY_DONE else _deal
	talker.say(table.right_clips[set_number - 1], follow)

func _start_recap() -> void:
	state = State.RECAP
	_set_locked(true)
	recap_index = -1
	_show_pictures(rules.recap_sets())
	_spin(rules.hour_of(shown_sets[0]))
	talker.say(RrkAssets.P1_CLOCK_RECAP_START_SOUND, _show_recap_picture.bind(0))

func _show_recap_picture(picture_index: int) -> void:
	if picture_index >= shown_sets.size():
		_cheer()
		return
	recap_index = picture_index
	_spin(rules.hour_of(shown_sets[picture_index]))
	pictures[picture_index].play_sequence(GO_SEQUENCE)

func _cheer() -> void:
	state = State.CHEER
	recap_index = -1
	_set_locked(false)
	var cheers: Array = RrkAssets.P1_CLOCK_CHEER_SOUNDS
	talker.say(cheers[rng.randi_range(0, cheers.size() - 1)], _next_story)

func _show_pictures(sets: Array[int]) -> void:
	for picture in pictures:
		players.erase(picture)
		picture.get_parent().remove_child(picture)
		picture.queue_free()
	pictures.clear()
	shown_sets = sets
	for ii in sets.size():
		var picture = load_sheet(RrkAssets.clock_picture_sheet(sets[ii]), PICTURE_LAYER)
		picture.set_placed_position(PICTURE_POSITIONS[ii])
		picture.show_cel(int(picture.sequences[GO_SEQUENCE].placements[0].frame))
		picture.sequence_finished.connect(_on_picture_finished.bind(ii))
		pictures.append(picture)

func _spin(hour_of_day: int) -> void:
	dial_target = HOUR_SEQUENCE + str(RrkCampClockRules.dial_hour(hour_of_day))
	dial.play_sequence(SPIN_SEQUENCE)

func _cel_rect(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size)

func _leave() -> void:
	if locked or leaving or talker == null:
		return
	leaving = true
	_set_locked(true)
	talker.stop()
	pool.stop_all()
	if not module.return_from_learn():
		module.replace_screen(PATH_SCREEN, path)

func _set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _on_dial_finished(sequence_name: String) -> void:
	if sequence_name == SPIN_SEQUENCE:
		dial.play_sequence(dial_target)

func _on_picture_finished(_sequence_name: String, picture_index: int) -> void:
	if state != State.RECAP or picture_index != recap_index or leaving:
		return
	talker.say(RrkAssets.clock_recap_sound(shown_sets[picture_index]), _show_recap_picture.bind(picture_index + 1))

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if talker == null or leaving:
		return
	if state == State.INTRO and finished_handle == intro_handle:
		intro_handle = TlcSoundPool.NO_HANDLE
		_next_story()
		return
	talker.on_sound_finished(finished_handle)
