class_name RrfWeekDaysWildlife
extends RefCounted

const WAIT_SITE = "week_days_wait"
const SOUND_SITE = "week_days_wildlife"
const SHORTEST_WAIT_TICKS = 40
const WAIT_STEP_TICKS = 10
const WAIT_CHOICES = 6

var ticks_left = 1
var _screen: RrfOutsideScreen = null
var _sounds: Array = []

static func create(screen: RrfOutsideScreen, sound_keys: Array) -> RrfWeekDaysWildlife:
	var wildlife = RrfWeekDaysWildlife.new()
	wildlife._screen = screen
	wildlife._sounds = sound_keys
	return wildlife

func tick() -> void:
	ticks_left -= 1
	if ticks_left > 0:
		return
	ticks_left = SHORTEST_WAIT_TICKS + WAIT_STEP_TICKS * _screen.pick(WAIT_SITE, WAIT_CHOICES)
	var key = str(_sounds[_screen.pick(SOUND_SITE, _sounds.size())])
	_screen.sounds.play(key, TlcSoundChannel.Category.EFFECT, 0.0, false, RrfAssets.OUTSIDE_EFFECT_PRIORITY)
