class_name RrfWordProblemsTalk
extends RefCounted

const CUB_REST_POSE = 1
const PAPA_REST_POSE = 0

var cub: RrfCharacter = null
var papa: RrfCharacter = null
var rabbit: RrfCharacter = null
var queue: RrfClipQueue = null
var requested: Array[String] = []
var _screen: RrfScreen = null

static func create(screen: RrfScreen, sounds: TlcSoundPool) -> RrfWordProblemsTalk:
	var talk = RrfWordProblemsTalk.new()
	talk._screen = screen
	talk.cub = talk._character(RrfAssets.WORD_PROBLEMS_CUB_SHEET, RrfAssets.WORD_PROBLEMS_CUB_LAYER)
	talk.papa = talk._character(RrfAssets.WORD_PROBLEMS_PAPA_SHEET, RrfAssets.WORD_PROBLEMS_PAPA_LAYER)
	talk.rabbit = talk._character(RrfAssets.WORD_PROBLEMS_RABBIT_SHEET, RrfAssets.WORD_PROBLEMS_PAPA_LAYER)
	talk._show_behind_track()
	talk.papa.rest(PAPA_REST_POSE)
	talk.queue = RrfClipQueue.create(screen, sounds)
	return talk

func say(speech: Array[Dictionary], on_reveal: Callable = Callable()) -> void:
	for line in speech:
		if line.has("reveal"):
			add_step(on_reveal.bind(line.reveal))
		elif line.has("gesture"):
			play_track(line.gesture)
		else:
			_add(str(line.clip), _speaker(line.speaker))

func play_track(track_key: String) -> void:
	_add(track_key, cub)

func rabbit_arrives() -> void:
	_add(RrfAssets.WORD_PROBLEMS_RABBIT_ARRIVES_TRACK, rabbit)

func say_sounds(keys: Array) -> void:
	for key in keys:
		_add(str(key), null)

func add_step(step: Callable) -> void:
	queue.add_action(RrfQueueAction.create(step))

func add_action(action: RrfQueueAction) -> void:
	queue.add_action(action)

func add_sound(sound_key: String) -> void:
	requested.append(sound_key)
	queue.add_sound(sound_key)

func start() -> void:
	queue.start_next()

func is_speaking() -> bool:
	return queue.is_busy()

func tick() -> void:
	queue.tick()
	if not queue.is_busy():
		cub.tick(_screen.module.random_pick)
		papa.tick(_screen.module.random_pick)

func rest() -> void:
	clear()
	cub.rest(CUB_REST_POSE)
	papa.rest(PAPA_REST_POSE)
	rabbit.hide()

func clear() -> void:
	queue.clear()
	requested.clear()

func stand_behind() -> void:
	cub.set_layer(RrfAssets.WORD_PROBLEMS_CUB_BEHIND_LAYER)
	_show_behind_track()

func stand_in_front() -> void:
	cub.set_layer(RrfAssets.WORD_PROBLEMS_CUB_LAYER)

func _show_behind_track() -> void:
	cub.show_track_frame(_screen.module.clips().clip(RrfAssets.WORD_PROBLEMS_BEHIND_TRACK).track, 0)

func _character(sheet_key: String, layer: int) -> RrfCharacter:
	return RrfCharacter.create(_screen, RrfCharacterSheet.from_pack(_screen.stage.pack, sheet_key), layer)

func _speaker(speaker: String) -> RrfCharacter:
	if speaker == RrfWordProblemsRules.SPEAKER_CUB:
		return cub
	return papa if speaker == RrfWordProblemsRules.SPEAKER_PAPA else rabbit

func _add(key: String, character: RrfCharacter) -> void:
	requested.append(key)
	queue.add_clip(_screen.module.clips().clip(key), character)
