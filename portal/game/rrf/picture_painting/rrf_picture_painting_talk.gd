class_name RrfPicturePaintingTalk
extends RefCounted

const REST_FRAME = 0

var pierre: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var rest_track: RrfTrack = null
var shows: RrfPicturePaintingShows = null
var _screen: RrfScreen = null
var _was_speaking = false

static func create(screen: RrfScreen, sounds: TlcSoundPool, rest_track_key: String, tour_shows: RrfPicturePaintingShows) -> RrfPicturePaintingTalk:
	var talk = RrfPicturePaintingTalk.new()
	talk._screen = screen
	talk.shows = tour_shows
	var sheet = RrfCharacterSheet.from_pack(screen.stage.pack, RrfAssets.PICTURE_PAINTING_PIERRE_SHEET)
	talk.pierre = RrfCharacter.create(screen, sheet, RrfAssets.PICTURE_PAINTING_PIERRE_LAYER)
	talk.queue = RrfClipQueue.create(screen, sounds)
	talk.rest_track = screen.module.clips().clip(rest_track_key).track
	talk.rest()
	return talk

func say(speech: Array[Dictionary]) -> void:
	for line in speech:
		if line.has("show"):
			queue.add_action(shows.action(str(line.show)))
			continue
		var key = str(line.get("clip", line.get("sound", "")))
		requested.append(key)
		var character = pierre if line.has("clip") else null
		queue.add_clip(_screen.module.clips().clip(key), character)
	_was_speaking = true
	queue.start_next()

func say_sounds(keys: Array) -> void:
	for key in keys:
		requested.append(str(key))
		queue.add_clip(_screen.module.clips().clip(str(key)))
		_was_speaking = true

func suspend() -> void:
	queue.drop_started_clip()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if _was_speaking and not queue.is_busy():
		_was_speaking = false
		rest()

func rest() -> void:
	pierre.show_track_frame(rest_track, REST_FRAME)

func cut() -> void:
	queue.clear()
	_was_speaking = false
	rest()

func clear() -> void:
	queue.clear()
