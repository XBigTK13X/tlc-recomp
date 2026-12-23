class_name RrfHubHost
extends RefCounted

const FIELD_FIRST_VISIT = "first_visit"
const FIELD_WELCOME = "welcome"
const FIELD_HINTS = "hints"
const FIELD_HOURS_LEFT = "hours_left"
const FIELD_HOURS_LEFT_ODDS = "hours_left_odds"
const FIELD_PLACES = "places"
const FIELD_PLACE = "place"
const FIELD_GREETING_TRACK = "greeting_track"
const FIELD_FAREWELL_TRACK = "farewell_track"
const FIELD_RETURN_VOICES = "return_voices"
const FIELD_CLOCK_GREETING = "clock_greeting_track"
const FIELD_CLOCK_FAREWELL = "clock_farewell_track"
const SIGN_IN_ARRIVAL = "sign_in"
const REST_POSE = 0
const FRONT_PLACES = ["store", "studio"]
const WELCOME_SITE = "hub_welcome"
const RETURN_SITE = "hub_return_"
const ODDS_SITE = "hub_hours_odds"
const HINT_SITE = "hub_hint"

var mouse: RrfCharacter = null
var queue: RrfClipQueue = null
var layer = RrfAssets.HUB_MOUSE_LAYER
var gesture_track = ""
var voice_keys: Array = []
var _screen: RrfScreen = null
var _voices: Dictionary = {}
var _travel: Dictionary = {}

static func create(screen: RrfScreen, sounds: TlcSoundPool) -> RrfHubHost:
	var host = RrfHubHost.new()
	host._screen = screen
	host._voices = screen.words().table(RrfAssets.TABLE_HUB_VOICES)
	host._travel = screen.words().table(RrfAssets.TABLE_TRAVEL)
	host.mouse = RrfCharacter.create(screen, RrfCharacterSheet.from_pack(screen.stage.pack, RrfAssets.HUB_MOUSE_SHEET), RrfAssets.HUB_MOUSE_LAYER)
	host.mouse.rest(REST_POSE)
	host.queue = RrfClipQueue.create(screen, sounds)
	return host

func place_data(place: String) -> Dictionary:
	for data in _travel[FIELD_PLACES]:
		if data[FIELD_PLACE] == place:
			return data
	return {}

func greet(arrival: String, is_first_visit: bool) -> void:
	var data = place_data(arrival)
	var voice = ""
	_set_front(arrival)
	if not data.is_empty():
		var returns: Array = data[FIELD_RETURN_VOICES]
		voice = returns[_screen.pick(RETURN_SITE + arrival, returns.size())]
	elif is_first_visit:
		voice = _voices[FIELD_FIRST_VISIT]
	else:
		var welcomes: Array = _voices[FIELD_WELCOME]
		voice = welcomes[_screen.pick(WELCOME_SITE, welcomes.size())]
	var says_hours = _screen.pick(ODDS_SITE, int(_voices[FIELD_HOURS_LEFT_ODDS])) == 0
	var voices = [voice]
	if says_hours and arrival != SIGN_IN_ARRIVAL:
		voices.append(hours_voice())
	_say(str(data.get(FIELD_GREETING_TRACK, _travel[FIELD_CLOCK_GREETING])), voices)

func hint() -> void:
	var hints: Array = _voices[FIELD_HINTS]
	var index = _screen.pick(HINT_SITE, hints.size() + 1)
	_set_front("")
	_say("", [hints[index] if index < hints.size() else hours_voice()])

func farewell(destination: String) -> void:
	var data = place_data(destination)
	_set_front(destination)
	_say(str(data.get(FIELD_FAREWELL_TRACK, _travel[FIELD_CLOCK_FAREWELL])), [])

func hours_voice() -> String:
	return _voices[FIELD_HOURS_LEFT][_screen.session().progress().hours_left() - 1] if _screen.session().has_active() else _voices[FIELD_HOURS_LEFT].back()

func settle() -> void:
	queue.clear()
	_set_front("")
	mouse.rest(REST_POSE)

func _set_front(place: String) -> void:
	layer = RrfAssets.HUB_MOUSE_FRONT_LAYER if FRONT_PLACES.has(place) else RrfAssets.HUB_MOUSE_LAYER
	mouse.set_layer(layer)

func _say(track_key: String, keys: Array) -> void:
	queue.clear()
	gesture_track = track_key
	voice_keys = keys
	if track_key != "":
		queue.add_clip(_screen.module.clips().clip(track_key), mouse)
	for key in keys:
		queue.add_clip(_screen.module.clips().clip(str(key)), mouse)
	queue.start_next()
