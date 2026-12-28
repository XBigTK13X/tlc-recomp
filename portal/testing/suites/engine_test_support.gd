extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const FIXTURE_TONE = "FIXTURE_256:1"
const FIXTURE_TONE_2048_FRAMES = "FIXTURE_256:2"
const FIXTURE_TONE_2047_FRAMES = "FIXTURE_256:3"
const FIXTURE_TONE_LONG = "FIXTURE_256:4"
const FIXTURE_TONE_BRIEF = "FIXTURE_256:5"
const FIXTURE_TONE_TINY = "FIXTURE_256:6"
const FIXTURE_TONE_22255_HERTZ = "FIXTURE_256:7"
const FIXTURE_TONE_SHORT = "FIXTURE_256:8"
const FIXTURE_TONE_EMPTY = "FIXTURE_256:9"
const CEL_SIZE = 4
const CEL_COUNT = 8
const RETAIL_PACK_PATH = "res://retail/rr1.tlczip"
const CATALOG_DIRECTORY_PREFIX = "--catalog-directory="

class FakeSoundChannel:
	extends RefCounted
	var playing = false
	var played: Array = []
	var stop_count = 0

	func play(key: String, priority: int) -> bool:
		played.append([key, priority])
		playing = true
		return true

	func is_playing() -> bool:
		return playing

	func stop() -> void:
		stop_count += 1
		playing = false

static func synthetic_sheet(track_events: Array, sheet_key: String = "TEST:1") -> TlcAnimationSheet:
	var tracks: Array = []
	for events in track_events:
		var track: Array[TlcAnimationEvent] = []
		for values in events:
			var flags = values[3] if values.size() > 3 else 0
			track.append(TlcAnimationEvent.create(values[0], values[1], values[2], flags))
		tracks.append(track)
	var regions: Array[Rect2i] = []
	for cel_index in CEL_COUNT:
		regions.append(Rect2i(cel_index * CEL_SIZE, 0, CEL_SIZE, CEL_SIZE))
	var image = Image.create_empty(CEL_SIZE * CEL_COUNT, CEL_SIZE, false, Image.FORMAT_LA8)
	return TlcAnimationSheet.create(sheet_key, tracks, regions, ImageTexture.create_from_image(image))

static func synthetic_stage() -> TlcStage:
	var stage = TlcStage.create(null)
	stage.random.seed = 1
	return stage

static func synthetic_actor(stage: TlcStage, track_events: Array, layer: int = 0) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(synthetic_sheet(track_events))
	return stage.add_actor(actor, layer)

static func synthetic_screen_actor(screen: TlcScreen, track_events: Array, sheet_key: String, layer: int) -> TlcActor:
	var actor = TlcActor.new()
	actor.load_sheet(synthetic_sheet(track_events, sheet_key))
	return screen.add_actor(actor, layer)

static func shown_cels(actor: TlcActor) -> Array:
	var result: Array = []
	for drawn in actor.drawn_cels:
		result.append([drawn.cel, drawn.position.x, drawn.position.y])
	return result

static func retail_pack() -> TlcPack:
	if not FileAccess.file_exists(RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + RETAIL_PACK_PATH)
		return null
	return TlcPack.open_path(RETAIL_PACK_PATH)

static func fixture_pack() -> TlcPack:
	return TlcPack.open_path(TestSupport.fixture_registry_path().get_base_dir().path_join("fixture.tlczip"))

static func tone(key: String) -> AudioStreamOggVorbis:
	var pack = fixture_pack()
	var stream: AudioStreamOggVorbis = pack.sound(key)
	pack.close()
	return stream

static func mouse_press(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, pressed: bool = true) -> InputEventMouseButton:
	var event = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = point
	return event

static func key_press(keycode: Key) -> InputEventKey:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event

static func wait_frames(runner: Node, count: int) -> void:
	for frame_index in count:
		await runner.get_tree().process_frame

static func catalog_directory() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CATALOG_DIRECTORY_PREFIX):
			return argument.trim_prefix(CATALOG_DIRECTORY_PREFIX)
	return ""
