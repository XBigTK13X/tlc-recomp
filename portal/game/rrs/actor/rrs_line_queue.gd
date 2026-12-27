class_name RrsLineQueue
extends RefCounted

signal ended

const CUE_SAM = "sam"
const CUE_VISITOR = "visitor"
const CUE_VISITOR_LEAVES = "visitor_leaves"
const CUE_PROP = "prop"
const PAUSE_STEP_MILLISECONDS = 125

var lips = RrsLips.new()
var speaker = CUE_SAM
var current_key = ""
var current_handle = TlcSoundPool.NO_HANDLE
var _screen: RrsScreen = null
var _cue: Callable
var _is_busy: Callable
var _talker: Callable
var _entries: Array = []
var _next_entry = 0
var _running = false
var _talking_actor: TlcActor = null
var _talking_speaker = CUE_SAM
var _rest_event = 0
var _held_entries: Array = []
var _pause_left = 0

static func create(screen: RrsScreen, cue: Callable, is_busy: Callable, talker: Callable) -> RrsLineQueue:
	var queue = RrsLineQueue.new()
	queue._screen = screen
	queue._cue = cue
	queue._is_busy = is_busy
	queue._talker = talker
	return queue

func start(entries: Array) -> void:
	stop()
	_entries = entries
	_next_entry = 0
	speaker = CUE_SAM
	_running = not entries.is_empty()
	_continue()

func start_after_clip(entries: Array) -> void:
	if current_key == "":
		start(entries)
		return
	_entries = entries
	_next_entry = 0

func stop() -> void:
	if current_key != "":
		_screen.stop_sound_key(current_key)
	current_key = ""
	current_handle = TlcSoundPool.NO_HANDLE
	_rest_mouth()
	_entries = []
	_next_entry = 0
	_pause_left = 0
	_running = false

func is_running() -> bool:
	return _running

func is_suspended() -> bool:
	return not _held_entries.is_empty()

func suspend() -> void:
	if not _running or is_suspended():
		return
	var resume_at = _next_entry - 1 if current_key != "" else _next_entry
	_held_entries = _entries.slice(maxi(resume_at, 0))
	stop()

func resume() -> void:
	if not is_suspended():
		return
	var held = _held_entries
	_held_entries = []
	start(held)

func drop_suspended() -> void:
	_held_entries = []

func advance(milliseconds: int) -> void:
	if _talking_actor != null:
		lips.counts_only = _is_hidden(_talking_speaker)
	lips.advance(milliseconds)
	_pause_left = maxi(_pause_left - milliseconds, 0)
	_continue()

func is_talking(actor: TlcActor) -> bool:
	return lips.is_running() and _talking_actor == actor

func forget_actor(actor: TlcActor) -> void:
	if _talking_actor == actor:
		lips.stop()
		_talking_actor = null

func _continue() -> void:
	while _running:
		if current_key != "":
			if _screen.module.host.sound_pool.is_active(current_handle):
				return
			current_key = ""
		if _pause_left > 0 or _is_busy.call():
			return
		if _next_entry >= _entries.size():
			_running = false
			ended.emit()
			return
		var entry: Dictionary = _entries[_next_entry]
		_next_entry += 1
		if entry.has("cue"):
			_take_cue(str(entry.cue))
		elif entry.has("pause"):
			_pause_left = int(entry.pause) * PAUSE_STEP_MILLISECONDS
		else:
			_say(entry)

func _take_cue(cue: String) -> void:
	if cue != CUE_PROP:
		speaker = CUE_SAM if cue == CUE_SAM else CUE_VISITOR
	_cue.call(cue)

func _say(entry: Dictionary) -> void:
	var talker: Dictionary = _talker.call(speaker)
	if talker.is_empty():
		return
	_rest_mouth()
	current_key = str(entry.sound)
	current_handle = _screen.play_sound(current_key, TlcSoundChannel.Category.SPEECH)
	if not entry.has("lips"):
		return
	lips.counts_only = talker.get("is_hidden", false)
	if lips.start(_screen.module.lips(str(entry.lips)), talker.actor, talker.offset, talker.rest):
		_talking_actor = talker.actor
		_talking_speaker = speaker
		_rest_event = talker.rest

func _rest_mouth() -> void:
	if lips.is_running() and not _is_hidden(_talking_speaker):
		_talking_actor.show_event(_rest_event)
	lips.stop()
	_talking_actor = null

func _is_hidden(who: String) -> bool:
	return _talker.call(who).get("is_hidden", false)
