extends Rr2Screen

const SKIP_SPOT = "skip"

var activity = ""
var cover: TlcInkRect = null
var engine_rabbit: TlcActor = null
var destination: TlcActor = null
var riding = false
var _leaving = false

func enter() -> void:
	stop_sound()
	stage.set_actor_step_milliseconds(Rr2Assets.MAIN_MENU_STEP_MILLISECONDS)
	stage.set_palette(Rr2Assets.MAIN_MENU_PALETTE)
	cover = TlcInkRect.create(FULL_SCREEN, darkest_ink_of(Rr2Assets.MAIN_MENU_PALETTE), true)
	stage.actor_layer.add_child(cover)
	_name_then_ride()

func exit() -> void:
	stop_sound()
	_remove_cover()
	stage.set_actor_step_ticks(1)

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		_arrive()

func on_key(keycode: Key) -> void:
	if keycode != KEY_ESCAPE:
		return
	_stop_ride()
	module.show_main_menu()

func _name_then_ride() -> void:
	if not await say_line(Rr2Assets.MAIN_MENU_SIGN_CLICK_SPEECH):
		return
	if not await say_line(Rr2Assets.MAIN_MENU_ACTIVITY_SPEECH[_activity_index()]):
		return
	_start_ride()
	if not await sequence.wait_ticks(1):
		return
	if await sequence.until_held(engine_rabbit):
		_arrive()

func _start_ride() -> void:
	riding = true
	_remove_cover()
	show_scene(Rr2Assets.TRAIN_RIDE_PALETTE, Rr2Assets.TRAIN_RIDE_BACKGROUND)
	engine_rabbit = _ride_actor(Rr2Assets.TRAIN_RIDE_RABBIT, Rr2Assets.TRAIN_RIDE_LAYER, Rr2Assets.TRAIN_RIDE_RABBIT_POSITION)
	_ride_actor(Rr2Assets.TRAIN_RIDE_SMOKE, Rr2Assets.TRAIN_RIDE_LAYER, Rr2Assets.TRAIN_RIDE_SMOKE_POSITION)
	_ride_actor(Rr2Assets.TRAIN_RIDE_MOUSE, Rr2Assets.TRAIN_RIDE_LAYER, Rr2Assets.TRAIN_RIDE_MOUSE_POSITION)
	for wheel_position in Rr2Assets.TRAIN_RIDE_SMALL_WHEEL_POSITIONS:
		_ride_actor(Rr2Assets.TRAIN_RIDE_SMALL_WHEEL, Rr2Assets.TRAIN_RIDE_LAYER, wheel_position)
	_ride_actor(Rr2Assets.TRAIN_RIDE_DRIVE_WHEELS, Rr2Assets.TRAIN_RIDE_LAYER, Rr2Assets.TRAIN_RIDE_DRIVE_WHEELS_POSITION)
	destination = _ride_actor(Rr2Assets.TRAIN_RIDE_DESTINATION, Rr2Assets.TRAIN_RIDE_LAYER, Rr2Assets.TRAIN_RIDE_DESTINATION_POSITION, _activity_index())
	_ride_actor(Rr2Assets.TRAIN_RIDE_TRACK_BED, Rr2Assets.TRAIN_RIDE_TRACK_BED_LAYER, Rr2Assets.TRAIN_RIDE_TRACK_BED_POSITION)
	_ride_actor(Rr2Assets.TRAIN_RIDE_COW_CATCHER, Rr2Assets.TRAIN_RIDE_COW_CATCHER_LAYER, Rr2Assets.TRAIN_RIDE_COW_CATCHER_POSITION)
	hotspots.add_rect(SKIP_SPOT, Rr2Assets.TRAIN_RIDE_SKIP_SPOT)
	sound_channel().play(Rr2Assets.TRAIN_RIDE_SOUND, Rr2Assets.MAIN_MENU_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _ride_actor(sheet_key: String, layer: int, base_position: Vector2i, track_index: int = FIRST_TRACK) -> TlcActor:
	var actor = create_placed_actor(sheet_key, layer, base_position)
	actor.play(track_index)
	actor.step()
	return actor

func _activity_index() -> int:
	return Rr2Session.ACTIVITIES.find(activity)

func _arrive() -> void:
	if _leaving:
		return
	_stop_ride()
	module.show_activity(activity)

func _stop_ride() -> void:
	_leaving = true
	sequence.cancel()
	stop_sound()

func _remove_cover() -> void:
	if cover == null:
		return
	stage.actor_layer.remove_child(cover)
	cover.free()
	cover = null
