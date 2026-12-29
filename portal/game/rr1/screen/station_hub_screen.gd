extends Rr1Screen

enum HubState { IDLE, PORTAL_CHOSEN, TALKING }

const RABBIT_LAYER = 10
const IDLE_LOOP_PRIORITY = 5
const CONTEXT = "hub"
const PORTALS = ["match", "sort", "label", "train"]
const PORTAL_HOTSPOTS = [Rect2i(0, 0, 256, 192), Rect2i(256, 0, 256, 192), Rect2i(0, 192, 256, 192), Rect2i(256, 192, 256, 192)]
const PORTAL_KEYS = [KEY_1, KEY_2, KEY_3, KEY_4]
const MAT_SPOT = "mat"
const MAT_HOTSPOT = Rect2i(443, 129, 57, 130)
const RABBIT_SPOT = "rabbit"
const RABBIT_HOTSPOT = Rect2i(5, 34, 64, 155)

var rabbit: TlcActor = null
var hub_state = HubState.IDLE
var chosen_activity = ""
var _help_requested = false

func enter() -> void:
	show_scene(Rr1Assets.HUB_PALETTE, Rr1Assets.HUB_BACKGROUND)
	for ii in PORTALS.size():
		hotspots.add_rect(PORTALS[ii], PORTAL_HOTSPOTS[ii])
		hotspots.bind_key(PORTAL_KEYS[ii], PORTALS[ii])
	hotspots.add_rect(MAT_SPOT, MAT_HOTSPOT)
	hotspots.add_rect(RABBIT_SPOT, RABBIT_HOTSPOT)
	rabbit = create_actor(Rr1Assets.HUB_RABBIT, RABBIT_LAYER)
	rabbit.play(Rr1Assets.SheetTrack.FIRST)

func exit() -> void:
	stop_sound()

func control_panel_context() -> String:
	return CONTEXT

func play_help() -> void:
	_help_requested = true

func on_tick() -> void:
	if not is_top_screen():
		return
	if _help_requested:
		_help_requested = false
		_start_help()
	if not module.session.hub_greeted:
		module.session.hub_greeted = true
		_start_talking(Rr1Assets.HUB_FIRST_VISIT_GREETING)
		rabbit.reset_when_sound_idle = true
	var channel = sound_channel()
	match hub_state:
		HubState.IDLE:
			if channel != null and not channel.is_playing():
				channel.play(Rr1Assets.HUB_IDLE_LOOP, IDLE_LOOP_PRIORITY, TlcSoundChannel.Category.EFFECT)
		HubState.PORTAL_CHOSEN:
			stop_sound()
			module.show_activity(chosen_activity)
		HubState.TALKING:
			if channel == null or not channel.is_playing():
				rabbit.reset_when_sound_idle = false
				rabbit.play(Rr1Assets.SheetTrack.FIRST)
				hub_state = HubState.IDLE

func options_spot() -> String:
	return MAT_SPOT

func can_toggle_options() -> bool:
	return super() and hub_state == HubState.IDLE

func on_hotspot(spot_name: String) -> void:
	if hub_state != HubState.IDLE:
		return
	if spot_name == MAT_SPOT:
		stop_sound()
		module.open_control_panel(CONTEXT)
	elif spot_name == RABBIT_SPOT:
		_start_help()
	elif PORTALS.has(spot_name):
		chosen_activity = spot_name
		hub_state = HubState.PORTAL_CHOSEN

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.open_quit_dialog()

func _start_help() -> void:
	if hub_state != HubState.IDLE:
		return
	stop_sound()
	_start_talking(Rr1Assets.HUB_HELP_LINE)

func _start_talking(line_key: String) -> void:
	hub_state = HubState.TALKING
	start_line(line_key)
	rabbit.resume()
