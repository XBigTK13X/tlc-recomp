class_name RrsSkillwayTalker
extends RefCounted

enum State { WAIT, LINE, PRAISE_PENDING, PRAISE }

const PRAISE_COUNT = 5

var speech: RrsSkillwaySpeech = null
var queue: RrsLineQueue = null
var state = State.WAIT
var idle_left = 0
var pending_hurt = ""
var music_started = false
var last_praise = -1
var _screen: RrsScreen = null
var _table: Dictionary = {}
var _rule_lines: Array = []
var _movement: RrsSkillwayMovement = null
var _sam: RrsSam = null
var _music: TlcMusicPlayer = null
var _music_key = ""
var _praise_handle = TlcSoundPool.NO_HANDLE
var _first_line_started = false

static func create(screen: RrsScreen, table: Dictionary, rule_lines: Array, music_key: String, movement: RrsSkillwayMovement, sam: RrsSam) -> RrsSkillwayTalker:
	var talker = RrsSkillwayTalker.new()
	talker._screen = screen
	talker._table = table
	talker._rule_lines = rule_lines
	talker._movement = movement
	talker._sam = sam
	talker._music_key = music_key
	talker.speech = RrsSkillwaySpeech.new(rule_lines.size(), table.how_to_lines.size(), screen.session().skillway_memory)
	talker.queue = RrsLineQueue.create(screen, talker._take_cue, talker._is_cue_busy, talker._talker)
	talker.queue.ended.connect(talker._on_ended)
	talker._music = screen.module.host.use_music_player()
	talker._music.stop()
	talker._music.seamless_loops = true
	movement.walked_left.connect(talker.speech.learn_left)
	movement.walked_right.connect(talker.speech.learn_right)
	movement.pressed_up.connect(talker.speech.learn_up)
	movement.reach_started.connect(talker.speech.learn_reach)
	movement.picture_changed.connect(talker._on_picture_changed)
	movement.fell.connect(talker.hurt)
	return talker

func advance(milliseconds: int) -> void:
	queue.advance(milliseconds)
	if state == State.WAIT:
		idle_left = maxi(idle_left - milliseconds, 0)
	elif state == State.PRAISE_PENDING:
		_check_praise_sound()
	if pending_hurt != "" and _movement.figure.is_standing():
		_screen.play_sound(pending_hurt)
		pending_hurt = ""
	_check_music()

func step(arrow_held: bool) -> void:
	if state == State.WAIT and idle_left <= 0 and not arrow_held:
		_start_line()

func key_pressed() -> void:
	if state == State.WAIT or state == State.LINE:
		queue.stop()
		state = State.WAIT
		idle_left = speech.idle_milliseconds()

func skip_wait() -> void:
	if state == State.WAIT:
		idle_left = 0

func clicked(on_sam: bool) -> void:
	queue.stop()
	state = State.WAIT
	idle_left = 0 if on_sam else speech.idle_milliseconds()

func request_praise(handle: int) -> void:
	if state != State.WAIT:
		return
	_praise_handle = handle
	state = State.PRAISE_PENDING

func hurt() -> void:
	var sounds: Array = _table.hurt_sounds
	var index = _screen.session().random.randi_range(0, sounds.size() - 1)
	if index < sounds.size() / 2:
		pending_hurt = str(sounds[index])
	else:
		_screen.play_sound(str(sounds[index]))

func suspend() -> void:
	if state == State.LINE:
		queue.suspend()
	elif state != State.WAIT:
		queue.stop()
		state = State.WAIT
		idle_left = speech.idle_milliseconds()

func resume() -> void:
	if queue.is_suspended():
		queue.resume()

func stop() -> void:
	queue.stop()
	queue.drop_suspended()
	_music.stop()

func is_talking() -> bool:
	return queue.is_talking(_sam.head)

func _start_line() -> void:
	var entries: Array = []
	for part in speech.next():
		if part.has("rule"):
			entries.append_array(_rule_lines[int(part.rule)])
		else:
			entries.append_array(_table.how_to_lines[int(part.how_to)])
	_first_line_started = true
	state = State.LINE
	_begin(entries)

func _begin(entries: Array) -> void:
	var spoken = entries.filter(func(entry): return entry.has("sound"))
	queue.start(spoken)
	if not queue.is_running():
		_on_ended()

func _check_praise_sound() -> void:
	if _screen.module.host.sound_pool.is_active(_praise_handle):
		return
	last_praise = RrsSkillwaySpeech.other_draw(PRAISE_COUNT, last_praise, _screen.session().random)
	var line = _table.praise_lines[last_praise]
	if line == null:
		_on_ended()
		return
	state = State.PRAISE
	_begin(line)

func _on_ended() -> void:
	state = State.WAIT
	idle_left = speech.idle_milliseconds()

func _on_picture_changed(_picture: int) -> void:
	speech.learn_picture()

func _check_music() -> void:
	if music_started or not _first_line_started or queue.is_running() or queue.is_suspended():
		return
	music_started = true
	_music.play(_music_key, true)
	_screen.module.apply_music()

func _take_cue(_cue: String) -> void:
	pass

func _is_cue_busy() -> bool:
	return false

func _talker(_speaker: String) -> Dictionary:
	return {"actor": _sam.head, "offset": RrsSam.MOUTH_OFFSET, "rest": RrsSam.HEAD_REST_EVENT, "is_hidden": not _movement.figure.is_standing()}
