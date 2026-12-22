class_name RrkClosingStories
extends RefCounted

const LAYER_STORY = 5
const SHOW = "Show"
const BENJI = "Benji"
const SMORE_PREFIX = "Smore"
const SMORE_COUNT = 5
const BABY_BEAR_SONG_ONE = 4

var screen: RrkCampScreen = null
var rules: RrkClosingRules = null
var camp: RrkClosingCamp = null
var active = false
var player: RrkAnimationPlayer = null
var smores: Array = []
var protected_handle = TlcSoundPool.NO_HANDLE
var started_story = 0
var ended_count = 0

func _init(owner_screen: RrkCampScreen, shared_rules: RrkClosingRules, shared_camp: RrkClosingCamp) -> void:
	screen = owner_screen
	rules = shared_rules
	camp = shared_camp

static func story_sheet(story: int) -> String:
	match story:
		1:
			return RrkAssets.CLOSING_BABS[2]
		2:
			return RrkAssets.CLOSING_READER_STORIES[0]
		3:
			return RrkAssets.CLOSING_PIERRE[0]
		4:
			return RrkAssets.CLOSING_BABY_BEAR[1]
		5:
			return RrkAssets.CLOSING_BABS[3]
		6:
			return RrkAssets.CLOSING_READER_STORIES[1]
		7:
			return RrkAssets.CLOSING_PIERRE[1]
		8:
			return RrkAssets.CLOSING_BABY_BEAR[2]
	return RrkAssets.CLOSING_SONG

static func story_sequence(story: int) -> String:
	return BENJI if story == 8 else SHOW

static func story_backdrop(story: int) -> int:
	match story:
		1, 5:
			return RrkAssets.CLOSING_BACKDROP_BABS
		2, 6:
			return RrkAssets.CLOSING_BACKDROP_READER
		3, 7:
			return RrkAssets.CLOSING_BACKDROP_PIERRE
		4, 8:
			return RrkAssets.CLOSING_BACKDROP_BABY_BEAR
	return RrkAssets.CLOSING_BACKDROP_MATTIE

func begin(story: int) -> void:
	if story <= 0:
		return
	started_story = story
	active = true
	camp.stop_talkers()
	camp.lock()
	camp.hide_everything()
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[story_backdrop(story)]
	screen.show_scene(backdrop, backdrop)
	if story == BABY_BEAR_SONG_ONE:
		_build_smores()
	player = screen.load_sheet(story_sheet(story), LAYER_STORY)
	player.sequence_finished.connect(_on_finished)
	player.screen_event.connect(_on_event)
	player.play_sequence(story_sequence(story))

func end_story() -> void:
	if not active:
		return
	active = false
	ended_count += 1
	_stop_voices()
	screen.free_player(player)
	player = null
	for smore in smores:
		screen.free_player(smore)
	smores.clear()
	rules.story_ended()
	var night = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_NIGHT]
	screen.show_scene(night, night)
	camp.show_camp()
	camp.unlock()

func _build_smores() -> void:
	for ii in SMORE_COUNT:
		var smore = screen.load_sheet(RrkAssets.CLOSING_SMORE, LAYER_STORY + 1)
		smore.play_sequence(SMORE_PREFIX + str(ii + 1))
		smore.visible = false
		smores.append(smore)

func _stop_voices() -> void:
	var handles: Array = screen.pool.playing_handles() + screen.pool.queued_handles()
	for handle in handles:
		if handle != protected_handle:
			screen.pool.stop(handle)

func _on_event(value: int) -> void:
	if value >= 1 and value <= smores.size():
		smores[value - 1].visible = true

func _on_finished(_sequence_name: String) -> void:
	end_story()
