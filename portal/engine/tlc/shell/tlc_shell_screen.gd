class_name TlcShellScreen
extends TlcScreen

const LINE_PRIORITY = 5
const FIRST_CEL = 0
const FIRST_TRACK = 0
const FULL_SCREEN = Rect2i(Vector2i.ZERO, TlcStage.NATIVE_SIZE)

func full_screen() -> Rect2i:
	return Rect2i(Vector2i.ZERO, stage.native_size)

func options_spot() -> String:
	return ""

func can_toggle_options() -> bool:
	return options_spot() != "" and not hotspots.input_locked and hotspots.is_enabled(options_spot())

func toggle_options() -> void:
	on_hotspot(options_spot())

func show_scene(palette_key: String, background_key: String) -> void:
	stage.set_palette(palette_key)
	stage.set_background(background_key)

func create_placed_actor(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = create_actor(sheet_key, layer)
	if actor != null:
		actor.set_base_position(base_position)
	return actor

func create_still_actor(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	var actor = create_placed_actor(sheet_key, layer, base_position)
	actor.show_still(FIRST_TRACK)
	return actor

func start_line(key: String) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.play(key, LINE_PRIORITY, TlcSoundChannel.Category.SPEECH)

func say_line(key: String) -> bool:
	return await sequence.say(key, LINE_PRIORITY)

func stop_sound() -> void:
	var channel = sound_channel()
	if channel != null:
		channel.stop()

func add_hotspot_for_actor_cel(spot_name: String, actor: TlcActor) -> void:
	hotspots.add_rect(spot_name, Rect2i(actor.base_position, actor.sheet.cel_size(FIRST_CEL)))

func add_hotspot_for_actor_frame(spot_name: String, actor: TlcActor, track_index: int, frame_index: int) -> void:
	var event = actor.sheet.frame_front_cel(track_index, frame_index)
	if event == null:
		return
	hotspots.add_rect(spot_name, Rect2i(actor.base_position + Vector2i(event.offset_x, event.offset_y), actor.sheet.cel_size(event.code)))

func is_top_screen() -> bool:
	return flow != null and flow.top_screen() == self
