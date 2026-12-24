class_name RrfFinaleTalk
extends RefCounted

const PRESS_SONG_SITE = "finale_press_song"
const FILM_SONG_SITE = "finale_film_song"
const RABBIT_REST_POSE = 1
const STILL_POSE = 0

var rabbit: RrfCharacter = null
var singer: RrfCharacter = null
var audience: RrfCharacter = null
var main: RrfClipQueue = null
var song: RrfClipQueue = null
var _clips: RrfClipLibrary = null

static func create(screen: TlcScreen, clips: RrfClipLibrary, sounds: TlcSoundPool) -> RrfFinaleTalk:
	var talk = RrfFinaleTalk.new()
	talk._clips = clips
	talk.rabbit = _character(screen, RrfAssets.FINALE_RABBIT_SHEET)
	talk.singer = _character(screen, RrfAssets.FINALE_SINGER_SHEET)
	talk.audience = _character(screen, RrfAssets.FINALE_AUDIENCE_SHEET)
	talk.main = RrfClipQueue.create(screen, sounds)
	talk.song = RrfClipQueue.create(screen, sounds)
	talk.show_listeners()
	return talk

func tick() -> void:
	main.tick()
	song.tick()

func release() -> void:
	main.clear()
	song.clear()

func rest_rabbit() -> void:
	rabbit.rest(RABBIT_REST_POSE)

func blink_rabbit(random_pick: RrfRandomPick) -> void:
	rabbit.tick(random_pick)

func show_listeners() -> void:
	singer.rest(STILL_POSE)
	audience.rest(STILL_POSE)

func hide_listeners() -> void:
	singer.hide()
	audience.hide()

func still_rabbit() -> void:
	rabbit.rest(STILL_POSE)

func open(scene: RrfFinaleScene) -> void:
	var low = RrfFinaleRules.figure_of(RrfFinaleRules.Region.LOW)
	scene.figure_comes(main, low)
	scene.figure_leaves(main, low)
	for key in RrfAssets.FINALE_OPENING_EFFECT_SOUNDS:
		_say(key, null)
	_say(RrfAssets.FINALE_OPENING_GESTURE_TRACK, rabbit)
	_say(RrfAssets.FINALE_OPENING_WELCOME_SOUND, rabbit)
	_say(RrfAssets.FINALE_OPENING_AUDIENCE_SOUND, audience)
	_say(RrfAssets.FINALE_OPENING_CUE_SOUND, rabbit)
	for ii in RrfAssets.FINALE_FIGURES.size():
		scene.figure_comes(main, ii)
	for key in RrfAssets.FINALE_OPENING_LAST_SOUNDS:
		_say(key, rabbit)
	song.add_clip(_clips.clip(RrfAssets.FINALE_SINGER_OPENING_SOUND), singer)
	main.start_next()
	song.start_next()

func sing_while_waiting() -> void:
	if song.is_busy():
		return
	song.add_clip(_clips.clip(RrfAssets.FINALE_SINGER_WAITING_SOUND), singer)
	song.start_next()

func sing_pressed(random_pick: RrfRandomPick) -> void:
	song.clear()
	song.add_clip(_clips.clip(RrfAssets.FINALE_SONG_GESTURE_TRACK), singer)
	_add_song(random_pick, PRESS_SONG_SITE)
	song.start_next()

func sing_after_film(random_pick: RrfRandomPick) -> void:
	song.clear()
	_add_song(random_pick, FILM_SONG_SITE)
	song.start_next()

func speak() -> void:
	main.clear()
	for key in RrfAssets.FINALE_REGION_SOUNDS:
		_say(key, rabbit)
	main.start_next()

func remind(step: RrfFinaleRules.Reminder) -> void:
	match step:
		RrfFinaleRules.Reminder.AUDIENCE:
			_say(RrfAssets.FINALE_REMINDER_AUDIENCE_SOUND, audience)
		RrfFinaleRules.Reminder.FIRST:
			_say(RrfAssets.FINALE_REMINDER_RABBIT_SOUNDS[0], rabbit)
		RrfFinaleRules.Reminder.SECOND:
			_say(RrfAssets.FINALE_REMINDER_RABBIT_SOUNDS[1], rabbit)
		RrfFinaleRules.Reminder.CHEER:
			for ii in 2:
				_say(RrfAssets.FINALE_REMINDER_CHEER_SOUND, audience)
	main.start_next()

func say_farewell() -> void:
	for key in RrfAssets.FINALE_FAREWELL_SOUNDS:
		_say(key, rabbit)

func _add_song(random_pick: RrfRandomPick, site: String) -> void:
	var choice = random_pick.pick(site, RrfAssets.FINALE_SONG_SOUNDS.size())
	song.add_clip(_clips.clip(RrfAssets.FINALE_SONG_SOUNDS[choice]), singer)

func _say(key: String, character: RrfCharacter) -> void:
	main.add_clip(_clips.clip(key), character)

static func _character(screen: TlcScreen, key: String) -> RrfCharacter:
	return RrfCharacter.create(screen, RrfCharacterSheet.from_pack(screen.stage.pack, key), RrfAssets.FINALE_CHARACTER_LAYER)
