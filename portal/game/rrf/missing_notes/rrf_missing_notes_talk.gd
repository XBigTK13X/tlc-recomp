class_name RrfMissingNotesTalk
extends RefCounted

const REST_POSE = 0

var mat: RrfCharacter = null
var pierre: RrfCharacter = null
var queue: RrfClipQueue = null
var gestures: RrfClipQueue = null
var requested: Array[String] = []
var gesture_requested: Array[String] = []
var playing_track: RrfTrack = null
var _screen: RrfScreen = null
var _was_speaking = false
var _was_gesturing = false

static func create(screen: RrfScreen, sounds: TlcSoundPool, playing_track_key: String) -> RrfMissingNotesTalk:
	var talk = RrfMissingNotesTalk.new()
	talk._screen = screen
	talk.mat = talk._character(RrfAssets.MISSING_NOTES_MAT_SHEET, RrfAssets.MISSING_NOTES_MAT_LAYER)
	talk.pierre = talk._character(RrfAssets.MISSING_NOTES_PIERRE_SHEET, RrfAssets.MISSING_NOTES_PIERRE_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.gestures = RrfClipQueue.create(screen, sounds)
	talk.playing_track = screen.module.clips().clip(playing_track_key).track
	return talk

func say(speech: Array[Dictionary]) -> void:
	for line in speech:
		var character = mat if line.speaker == RrfMissingNotesSpeeches.MAT else pierre
		requested.append(str(line.clip))
		queue.add_clip(_screen.module.clips().clip(str(line.clip)), character)
	_was_speaking = true
	queue.start_next()

func add_action(action: RrfQueueAction) -> void:
	queue.add_action(action)
	_was_speaking = true

func start() -> void:
	queue.start_next()

func say_sounds(keys: Array) -> void:
	for key in keys:
		requested.append(str(key))
		queue.add_clip(_screen.module.clips().clip(str(key)))
	_was_speaking = true
	queue.start_next()

func gesture(clip_key: String) -> void:
	gestures.clear()
	gesture_requested.append(clip_key)
	gestures.add_clip(_screen.module.clips().clip(clip_key), mat)
	_was_gesturing = true
	gestures.start_next()

func pose_piano(frame: int) -> void:
	pierre.show_track_frame(playing_track, frame)

func rest_pierre() -> void:
	pierre.rest(REST_POSE)

func rest() -> void:
	_was_speaking = false
	_was_gesturing = false
	rest_pierre()
	mat.rest(REST_POSE)

func is_speaking() -> bool:
	return queue.is_busy()

func is_gesturing() -> bool:
	return gestures.is_busy()

func tick() -> void:
	queue.tick()
	gestures.tick()
	if _was_gesturing and not gestures.is_busy():
		_was_gesturing = false
		mat.rest(REST_POSE)
	if queue.is_busy():
		return
	if _was_speaking:
		_was_speaking = false
		rest_pierre()
		if not gestures.is_busy():
			mat.rest(REST_POSE)
	pierre.tick(_screen.module.random_pick)
	if not gestures.is_busy():
		mat.tick(_screen.module.random_pick)

func clear() -> void:
	queue.clear()
	gestures.clear()

func _character(sheet_key: String, layer: int) -> RrfCharacter:
	var sheet = RrfCharacterSheet.from_pack(_screen.stage.pack, sheet_key)
	var character = RrfCharacter.create(_screen, sheet, layer)
	character.rest(REST_POSE)
	return character
