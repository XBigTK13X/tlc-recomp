extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const RETAIL_PACK_PATH = "res://retail/rrf.tlczip"
const HIDDEN = RrfCharacter.HIDDEN_FRAME
const BODY = 0
const EYES = 1
const TALKER = 2
const ARM = 3
const BLINK_SEED = 7

class FakePool:
	extends TlcSoundPool
	var positions: Dictionary = {}
	var played: Array = []
	var stopped: Array = []

	func play(key: String, _category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT, _volume_db: float = 0.0, loop: bool = false, priority: int = 0) -> int:
		played.append([key, loop, priority])
		positions[played.size()] = 0
		return played.size()

	func position_ms(handle: int) -> int:
		return positions.get(handle, NO_POSITION)

	func is_active(handle: int) -> bool:
		return positions.has(handle)

	func stop(handle: int) -> void:
		stopped.append(handle)
		positions.erase(handle)

var _stage: TlcStage
var _screen: TlcScreen
var _pool: FakePool
var _queue: RrfClipQueue

func run(runner: Node) -> void:
	for test_name in [
		"_test_parts_and_layers", "_test_hidden_parts", "_test_short_rows", "_test_rest_frames", "_test_blink",
		"_test_one_frame_eyes", "_test_blink_waits_for_speech", "_test_late_tick", "_test_uneven_ends",
		"_test_clip_without_track", "_test_track_without_sound", "_test_sheet_clip", "_test_queue_order",
		"_test_clear", "_test_unstarted_action_waits", "_test_action_restarts_queue", "_test_actor_animation",
		"_test_two_queues", "_test_release",
	]:
		_stage = EngineTestSupport.synthetic_stage()
		_stage.newer_underneath_on_equal_layer = true
		_screen = TlcScreen.new()
		_screen.stage = _stage
		_pool = FakePool.new()
		_queue = RrfClipQueue.create(_screen, _pool)
		call(test_name, runner)
		_queue.clear()
		_screen.release_owned_nodes()
		_screen.free()
		_pool.free()
		_stage.free()
	_test_retail(runner)

func _rows(count: int, first_cel: int = 0) -> Array:
	return range(count).map(func(index): return [(first_cel + index) % EngineTestSupport.CEL_COUNT, index * 10, first_cel])

func _sheet(eye_frames: int = 2, talker_frames: int = 9, talker_name: String = "TalkerB") -> RrfCharacterSheet:
	var parts = [{"name": "Body", "layer": 0}, {"name": "Eyes1", "layer": 1}, {"name": talker_name, "layer": 1}, {"name": "Arm", "layer": 0}]
	var poses = [
		{"name": "Stand", "parts": [_rows(3), _rows(eye_frames, 1), _rows(talker_frames, 2), _rows(2, 3)]},
		{"name": "Point", "parts": [_rows(1, 5), _rows(eye_frames, 6), _rows(5, 7), null]},
	]
	return RrfCharacterSheet.create(EngineTestSupport.synthetic_sheet([]), parts, poses)

func _character(sheet: RrfCharacterSheet = _sheet(), layer: int = 5) -> RrfCharacter:
	return RrfCharacter.create(_screen, sheet, layer)

func _talk(frame_count: int = 4) -> RrfTrack:
	var poses = range(frame_count).map(func(_index): return 0)
	var talker = range(frame_count)
	return RrfTrack.for_character(poses, [poses, poses, talker, poses])

func _tick(count: int = 1) -> void:
	for ii in count:
		_stage.step_actors()
		_queue.tick()

func _test_parts_and_layers(runner: Node) -> void:
	var character = _character()
	var parts = character.part_actors
	runner.assert_true(parts.map(func(actor): return actor.layer) == [5, 6, 6, 5], "a part lies on the screen layer plus its own offset")
	runner.assert_true(_stage.active_actors() == [parts[BODY], parts[ARM], parts[EYES], parts[TALKER]], "a later part is in front on an equal layer")
	character.show_pose(1)
	character.rest(0)
	runner.assert_true(_stage.active_actors() == [parts[BODY], parts[ARM], parts[EYES], parts[TALKER]], "hiding and showing parts keeps their order")
	character.set_layer(15)
	runner.assert_true(parts.map(func(actor): return actor.layer) == [15, 16, 16, 15] and _stage.active_actors() == [parts[BODY], parts[ARM], parts[EYES], parts[TALKER]], "a new screen layer moves every part and keeps their order")
	_stage.newer_underneath_on_equal_layer = false
	var other = _character(_sheet(), 30).part_actors
	runner.assert_true(_stage.active_actors().slice(4) == [other[BODY], other[ARM], other[EYES], other[TALKER]], "the part order does not depend on the stage option")

func _test_hidden_parts(runner: Node) -> void:
	var character = _character()
	character.show_track_frame(RrfTrack.for_character([0], [[2], [1], [3], [1]]), 0)
	runner.assert_true(character.shown_frames == [2, 1, 3, 1] and EngineTestSupport.shown_cels(character.part_actors[BODY]) == [[2, 20, 0]], "a track frame names one frame per part")
	character.show_track_frame(RrfTrack.for_character([0], [[254], [255], [3], [2]]), 0)
	runner.assert_true(character.shown_frames == [HIDDEN, HIDDEN, 3, HIDDEN] and character.part_actors[BODY].drawn_cels.is_empty(), "both markers and a frame the part does not have hide it")
	character.show_track_frame(RrfTrack.for_character([1], [[0], [0], [0], [0]]), 0)
	runner.assert_true(character.pose == 1 and character.shown_frames == [0, 0, 0, HIDDEN], "a part missing from the pose is hidden")
	character.hide()
	runner.assert_true(character.shown_frames == [HIDDEN, HIDDEN, HIDDEN, HIDDEN], "without a pose nothing shows")

func _test_short_rows(runner: Node) -> void:
	var character = _character()
	var track = RrfTrack.for_character([0, 0, 0], [[1, 1, 1], [0]])
	character.show_track_frame(track, 1)
	runner.assert_true(track.frame_count == 3 and character.shown_frames == [1, HIDDEN, HIDDEN, HIDDEN], "a row that is over and a part without a row are hidden")
	runner.assert_true(RrfTrack.for_character([0, 0, 0, 0], [[1, 1]]).frame_count == 2, "the pose row does not count for the length")

func _test_rest_frames(runner: Node) -> void:
	var nine = _character()
	nine.rest(0)
	runner.assert_true(nine.shown_frames == [0, 1, 0, 0], "at rest a talker of 9 frames shows its first and the eyes are open")
	var ten = _character(_sheet(2, 10))
	ten.rest(0)
	runner.assert_true(ten.shown_frames == [0, 1, 9, 0], "at rest a talker of 10 frames shows its last")
	var other = _character(_sheet(2, 10, "DownTalker"))
	other.rest(0)
	runner.assert_true(other.shown_frames == [0, 1, 0, 0], "only the start of a part name counts")

func _blink_ticks(character: RrfCharacter, tick_count: int) -> Array:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = BLINK_SEED
	var blinks: Array = []
	for ii in tick_count:
		character.tick(random_pick)
		if character.shown_frames[EYES] == 0:
			blinks.append(ii)
	return blinks

func _gaps_are_long(blinks: Array) -> bool:
	return range(1, blinks.size()).all(func(index): return blinks[index] - blinks[index - 1] >= 10)

func _test_blink(runner: Node) -> void:
	var character = _character()
	character.rest(0)
	var blinks = _blink_ticks(character, 3000)
	runner.assert_true(blinks.size() > 20 and blinks.size() < 80 and _gaps_are_long(blinks), "a blink lasts one tick, is rare, and waits a second after the last one " + str(blinks.size()))
	character.rest(0)
	runner.assert_true(_blink_ticks(character, 3000).size() == blinks.size(), "a seeded blink repeats")

func _test_one_frame_eyes(runner: Node) -> void:
	var character = _character(_sheet(1))
	character.rest(0)
	runner.assert_true(character.shown_frames[EYES] == HIDDEN, "eyes of one frame are hidden at rest")
	var blinks = _blink_ticks(character, 3000)
	runner.assert_true(blinks.size() > 20 and _gaps_are_long(blinks), "eyes of one frame show it only to blink")

func _test_blink_waits_for_speech(runner: Node) -> void:
	var character = _character()
	character.rest(0)
	character.show_part_frame(EYES, 0)
	character.tick(RrfRandomPick.new(), true)
	runner.assert_true(character.shown_frames[EYES] == 0, "the eyes are left alone while the character speaks")
	character.tick(RrfRandomPick.new())
	runner.assert_true(character.shown_frames[EYES] == 1, "the eyes open again afterwards")

func _test_late_tick(runner: Node) -> void:
	var character = _character()
	_queue.add_clip(RrfClip.create("voice", _talk(8)), character)
	runner.assert_true(_pool.played.is_empty(), "a clip starts with the queue, not when it is added")
	_tick()
	runner.assert_true(_pool.played == [["voice", false, 10]] and character.shown_frames[TALKER] == 0, "a clip starts its sound with its first frame")
	_pool.positions[1] = 130
	_tick()
	runner.assert_true(character.shown_frames[TALKER] == 1, "the frame is the sound position in tenths of a second")
	_pool.positions[1] = 560
	_tick()
	runner.assert_true(character.shown_frames[TALKER] == 5, "a late tick skips frames")

func _test_uneven_ends(runner: Node) -> void:
	var character = _character()
	_queue.add_clip(RrfClip.create("long", _talk(2)), character)
	_tick()
	_pool.positions[1] = 700
	_tick()
	runner.assert_true(_queue.is_busy() and character.shown_frames[TALKER] == 0, "a longer sound holds the clip after its track is over")
	_pool.positions.clear()
	_tick()
	runner.assert_true(not _queue.is_busy(), "the clip ends with its sound")
	_queue.add_clip(RrfClip.create("short", _talk(4)), character)
	_tick()
	_pool.positions[2] = 100
	_tick()
	_pool.positions.clear()
	_tick()
	runner.assert_true(character.shown_frames[TALKER] == 2 and _queue.is_busy(), "a longer track goes on by ticks after its sound")
	_tick(2)
	runner.assert_true(not _queue.is_busy() and character.shown_frames[TALKER] == 3, "the clip ends with its track and leaves the last frame")

func _test_clip_without_track(runner: Node) -> void:
	var character = _character()
	character.rest(1)
	var before = character.shown_frames.duplicate()
	_queue.add_clip(RrfClip.create("voice"), character)
	_tick(5)
	runner.assert_true(_queue.is_busy() and character.shown_frames == before, "a clip without a track leaves the character alone")
	_pool.positions.clear()
	_tick()
	runner.assert_true(not _queue.is_busy(), "a clip without a track ends with its sound")

func _test_track_without_sound(runner: Node) -> void:
	var character = _character()
	_queue.add_clip(RrfClip.create("", _talk(3)), character)
	var shown: Array = []
	while _queue.is_busy() and shown.size() < 10:
		_tick()
		shown.append(character.shown_frames[TALKER])
	runner.assert_true(shown == [0, 1, 2, 2] and _pool.played.is_empty(), "a track without a sound counts ticks " + str(shown))

func _test_sheet_clip(runner: Node) -> void:
	var sheet = EngineTestSupport.synthetic_sheet([[[1, 2, 4], [0, 0, -12], [3, 4, 6], [0, 0, -1]]])
	_queue.add_sheet_clip(RrfClip.create("", RrfTrack.for_sheet([2, 1, 0])), sheet, 3, Vector2i(10, 10))
	_tick()
	var actor = _screen.actors()[0]
	runner.assert_true(actor.layer == 3 and EngineTestSupport.shown_cels(actor) == [[6, 13, 14]], "a plain sheet follows its track at the given place")
	_tick()
	runner.assert_true(actor.drawn_cels.is_empty(), "an empty frame of the sheet is blank")
	_tick(2)
	runner.assert_true(not _queue.is_busy() and _screen.actors().is_empty(), "the sheet is removed at the end")

func _test_queue_order(runner: Node) -> void:
	var character = _character()
	var steps_left = [2]
	var log: Array = []
	var sheet = EngineTestSupport.synthetic_sheet([[[0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	_queue.add_sound("chime")
	_queue.add_action(RrfQueueAction.create(func(): log.append("begin"), func(): steps_left[0] -= 1, func(): return log == ["begin"] and steps_left[0] > 0, func(): log.append("finish")))
	_queue.add_animation(sheet, 2)
	_queue.add_clip(RrfClip.create("voice", _talk(1)), character)
	_tick()
	runner.assert_true(_pool.played == [["chime", false, 50]] and log == ["begin"] and steps_left[0] == 1, "a sound does not hold up the queue, an action does")
	_tick()
	var actor = _screen.actors().back()
	runner.assert_true(log == ["begin", "finish"] and EngineTestSupport.shown_cels(actor) == [[1, 0, 0]] and _pool.played.size() == 1, "the animation starts when the action is done")
	_tick()
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[2, 0, 0]], "the animation plays on")
	_tick()
	runner.assert_true(_screen.actors().size() == 4 and _pool.played.back() == ["voice", false, 10], "the clip starts in the tick that ends the animation")
	_pool.positions.clear()
	_tick()
	runner.assert_true(not _queue.is_busy(), "the queue ends with its last item")

func _test_clear(runner: Node) -> void:
	var character = _character()
	var finished = [0]
	var sheet = EngineTestSupport.synthetic_sheet([[[0, 0, 1], [0, 0, 2], [0, 0, -1]]])
	_queue.add_clip(RrfClip.create("voice", _talk(4)), character)
	_queue.add_animation(sheet, 2)
	_queue.add_action(RrfQueueAction.create(func(): finished[0] += 100, Callable(), Callable(), func(): finished[0] += 1))
	_queue.add_sound("chime")
	_tick(2)
	_queue.clear()
	runner.assert_true(not _queue.is_busy() and _pool.stopped == [1] and _pool.played.size() == 1, "clearing stops the clip and starts nothing else")
	runner.assert_true(finished[0] == 1, "a waiting action is finished without a start")
	_queue.add_animation(sheet, 2)
	_tick()
	_queue.clear()
	runner.assert_true(_screen.actors().size() == 4, "clearing removes the sprite of an animation")
	_queue.add_sound("chime")
	_queue.start_next()
	runner.assert_true(not _queue.is_busy() and _pool.played.back()[0] == "chime", "the queue can be used again and started between ticks")

func _test_unstarted_action_waits(runner: Node) -> void:
	var other_is_busy = [true]
	var counts = [0, 0]
	_queue.add_action(RrfQueueAction.create(func(): counts[0] += 1, func(): counts[1] += 1, func(): return other_is_busy[0]))
	_tick(2)
	runner.assert_true(counts == [0, 2] and _queue.is_busy(), "an action that is busy before its start waits")
	other_is_busy[0] = false
	_tick()
	runner.assert_true(counts == [1, 2] and not _queue.is_busy(), "it starts when it is free")

func _test_action_restarts_queue(runner: Node) -> void:
	_queue.add_action(RrfQueueAction.create(func():
		_queue.clear()
		_queue.add_sound("after")))
	_queue.add_sound("dropped")
	_tick()
	runner.assert_true(_pool.played.map(func(entry): return entry[0]) == ["after"] and not _queue.is_busy(), "an action can clear and refill its own queue")

func _test_actor_animation(runner: Node) -> void:
	var actor = EngineTestSupport.synthetic_screen_actor(_screen, [[[9, 9, 7], [0, 0, -1]]], "TEST:2", 4)
	actor.show_frame(0, 0)
	var sheet = EngineTestSupport.synthetic_sheet([[[0, 0, 1], [0, 0, 2], [3, 0, -500], [0, 0, 3], [0, 0, -1]]])
	_queue.add_actor_animation(actor, sheet, false, Vector2i(5, 5), 0, 2)
	_tick()
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[1, 5, 5]], "an animation can use an actor of the screen")
	_tick(2)
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[7, 9, 9]] and not _queue.is_busy(), "afterwards the actor shows its former picture")
	_queue.add_actor_animation(actor, sheet, true, Vector2i.ZERO, 1)
	_tick(3)
	runner.assert_true(EngineTestSupport.shown_cels(actor) == [[3, 0, 0]] and not _queue.is_busy(), "or keeps the last frame")
	runner.assert_true(_pool.played == [["TEST:1_3", false, 30]], "a sound cue of the animation plays")

func _test_two_queues(runner: Node) -> void:
	var other = RrfClipQueue.create(_screen, _pool)
	_queue.add_clip(RrfClip.create("first"))
	other.add_clip(RrfClip.create("second"))
	_tick()
	other.tick()
	_queue.clear()
	runner.assert_true(_pool.played.size() == 2 and not _queue.is_busy() and other.is_busy(), "queues run at once and do not touch each other")
	other.clear()

func _test_release(runner: Node) -> void:
	var character = _character()
	_queue.add_clip(RrfClip.create("voice", _talk(4)))
	_tick()
	character.release()
	runner.assert_true(_screen.actors().is_empty() and _stage.active_actors().is_empty(), "a released character leaves no part behind")

func _test_retail(runner: Node) -> void:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return
	var pack = TlcPack.open_path(RETAIL_PACK_PATH)
	var library = RrfClipLibrary.from_pack(pack)
	var sheet = RrfCharacterSheet.from_pack(pack, RrfAssets.HUB_MOUSE_SHEET)
	var voice = library.clip(RrfWords.from_pack(pack).table(RrfAssets.TABLE_HUB_VOICES).welcome[0])
	runner.assert_true(voice.sound_key != "" and voice.track != null and voice.track.is_character_track, "a retail voice has its sound and its track")
	_stage = TlcStage.create(pack)
	_screen = TlcScreen.new()
	_screen.stage = _stage
	var character = RrfCharacter.create(_screen, sheet, 0)
	character.rest(0)
	var resting = character.shown_frames.duplicate()
	var talker_frames: Dictionary = {}
	for ii in voice.track.frame_count:
		character.show_track_frame(voice.track, ii)
		talker_frames[character.shown_frames.duplicate()] = true
	runner.assert_true(resting.any(func(frame): return frame != HIDDEN) and talker_frames.size() > 3, "the retail hub character rests and speaks")
	_screen.release_owned_nodes()
	_screen.free()
	_stage.free()
	pack.close()
