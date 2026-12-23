class_name RrfCoinCounterCut
extends RefCounted

const REST_POSE = 0

var rabbit: RrfCharacter = null
var rabbit_sheet = ""
var is_shown = false
var _screen: RrfScreen = null
var _talk: RrfCoinCounterTalk = null
var _hidden: Array[TlcActor] = []

static func create(screen: RrfScreen, talk: RrfCoinCounterTalk) -> RrfCoinCounterCut:
	var cut = RrfCoinCounterCut.new()
	cut._screen = screen
	cut._talk = talk
	return cut

func open(sheet_key: String, clip_id: int) -> void:
	is_shown = true
	rabbit_sheet = sheet_key
	for actor in _screen.actors():
		if actor.visible:
			actor.visible = false
			_hidden.append(actor)
	_screen.show_scene(RrfAssets.COIN_COUNTER_PICTURE_PALETTE, RrfAssets.COIN_COUNTER_PICTURE_BACKGROUND)
	rabbit = RrfCharacter.create(_screen, RrfCharacterSheet.from_pack(_screen.stage.pack, sheet_key), RrfAssets.COIN_COUNTER_RABBIT_LAYER)
	rabbit.rest(REST_POSE)
	_talk.say_as(clip_id, rabbit)
	_talk.start()

func close() -> void:
	if not is_shown:
		return
	is_shown = false
	_talk.queue.clear()
	rabbit.release()
	rabbit = null
	_screen.show_scene(RrfAssets.COIN_COUNTER_PALETTE, RrfAssets.COIN_COUNTER_BACKGROUND)
	for actor in _hidden:
		actor.visible = true
	_hidden.clear()
