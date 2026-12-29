class_name RrkPopScreen
extends RrkCampScreen

const CATCH_SPOT = "catch"
const EYES_SPOT = "eyes"
const PAD_SPOT = "pad"
const IDLE_BLINK_TICKS = 130
const QUIT_SCREEN = "quit_box"
const DESTINATIONS = ["menu", "sign_in", "progress", "education"]
const DESTINATION_CLIPS = {"menu": RrkAssets.POP_CLIP_MENU, "sign_in": RrkAssets.POP_CLIP_SIGN_IN, "progress": RrkAssets.POP_CLIP_PROGRESS, "education": RrkAssets.POP_CLIP_EDUCATION}
const DESTINATION_SCREENS = {"sign_in": "sign_in", "progress": "progress"}
const CAMPSITE_SCREEN = "campsite"

var pad: RrkAnimationPlayer = null
var eyes: RrkAnimationPlayer = null
var buttons: Dictionary = {}
var pages: RrkPopPages = null
var pending = ""
var pending_handle = TlcSoundPool.NO_HANDLE
var closing = false
var _idle_ticks = 0

func enter() -> void:
	freezes_screens_below = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	pad = load_sheet(RrkAssets.POP_BACK, RrkAssets.POP_PAD_LAYER)
	pad.set_placed_position(RrkAssets.POP_PAD_POSITION)
	eyes = load_sheet(RrkAssets.POP_EYES, RrkAssets.POP_BUTTON_LAYER)
	eyes.set_placed_position(RrkAssets.POP_EYES_POSITION)
	eyes.show_cel(0)
	eyes.sequence_finished.connect(_on_eyes_finished)
	hotspots.add_rect(CATCH_SPOT, full_screen())
	spot_cursors[CATCH_SPOT] = RrkAssets.CURSOR_ARROW
	_add_predicate(PAD_SPOT, pad)
	spot_cursors[PAD_SPOT] = RrkAssets.CURSOR_ARROW
	_add_predicate(EYES_SPOT, eyes)
	for button_name in RrkAssets.POP_BUTTON_ORDER:
		var button = load_sheet(RrkAssets.POP_BUTTON_SHEETS[button_name], RrkAssets.POP_BUTTON_LAYER)
		button.set_placed_position(RrkAssets.POP_BUTTON_POSITIONS[button_name])
		button.show_cel(0)
		buttons[button_name] = button
		_add_predicate(button_name, button)
		add_button_face(button_name, button, 0)
	for toggle_name in RrkAssets.POP_TOGGLES:
		_show_toggle(toggle_name)
	pages = RrkPopPages.new()
	pages.screen = self

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if pool != null and pending_handle != TlcSoundPool.NO_HANDLE:
		pool.stop(pending_handle)
	pending = ""
	pending_handle = TlcSoundPool.NO_HANDLE
	pages.release()
	free_players()
	buttons.clear()
	pad = null
	eyes = null

func on_tick() -> void:
	_idle_ticks += 1
	if _idle_ticks < IDLE_BLINK_TICKS:
		return
	_idle_ticks = 0
	if not closing and not eyes.playing:
		eyes.play_sequence(RrkAssets.SEQUENCE_EYES_BLINK)

func inert_spots() -> Array:
	return [PAD_SPOT]

func on_hotspot(spot_name: String) -> void:
	_idle_ticks = 0
	if pages.on_hotspot(spot_name):
		return
	if spot_name == CATCH_SPOT or spot_name == EYES_SPOT:
		request_close()
	elif RrkAssets.POP_TOGGLES.has(spot_name):
		toggle(spot_name)
	elif DESTINATIONS.has(spot_name):
		begin_destination(spot_name)
	elif spot_name == "stop":
		module.show_screen(QUIT_SCREEN)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		handle_back()

func handle_back() -> void:
	if hotspots.input_locked or closing:
		return
	if pages.is_active():
		pages.done()
	else:
		request_close()

func set_pad_visible(shown: bool) -> void:
	for button in buttons.values():
		button.visible = shown
	eyes.visible = shown
	for spot_name in buttons.keys() + [EYES_SPOT, CATCH_SPOT]:
		hotspots.set_enabled(spot_name, shown)

func toggle(toggle_name: String) -> void:
	if closing or pending != "":
		return
	var enabled = RrkPopRules.toggle(module.session, toggle_name)
	_show_toggle(toggle_name)
	eyes.play_sequence(RrkAssets.SEQUENCE_EYES_BLINK)
	play_clip(RrkAssets.pop_button_sound(RrkPopRules.toggle_clip(toggle_name, enabled)))

func begin_destination(destination: String) -> void:
	if closing or pending != "":
		return
	pending = destination
	hotspots.input_locked = true
	eyes.play_sequence(RrkAssets.SEQUENCE_EYES_BLINK)
	pending_handle = play_clip(RrkAssets.pop_button_sound(DESTINATION_CLIPS[destination]))
	if pending_handle == TlcSoundPool.NO_HANDLE:
		_run_pending()

func can_toggle_options() -> bool:
	return not closing and pending == ""

func toggle_options() -> void:
	request_close()

func request_close() -> void:
	if closing or pending != "":
		return
	closing = true
	eyes.play_sequence(RrkAssets.SEQUENCE_EYES_SQUEEZE)

func save_profile() -> void:
	if module.session.has_active():
		module.session.save()

func _show_toggle(toggle_name: String) -> void:
	button_faces.set_base(toggle_name, RrkPopRules.toggle_cel(RrkPopRules.toggle_enabled(module.session, toggle_name)))

func _add_predicate(spot_name: String, player: RrkAnimationPlayer) -> void:
	var bounds = Rect2i(player.placed_position(), player.cel_regions[0].size)
	hotspots.add_predicate(spot_name, bounds, func(point): return player.current_cel_pixel(Vector2(point)))

func _run_pending() -> void:
	var destination = pending
	pending = ""
	pending_handle = TlcSoundPool.NO_HANDLE
	save_profile()
	hotspots.input_locked = false
	if destination == "education":
		pages.open_topics()
	elif destination == "menu":
		module.replace_screen(CAMPSITE_SCREEN, RrkPopRules.menu_mode(module.session))
	else:
		module.replace_screen(DESTINATION_SCREENS[destination])

func _on_sound_finished(handle: int, _key: String) -> void:
	if pending != "" and handle == pending_handle:
		_run_pending()

func _on_eyes_finished(_sequence_name: String) -> void:
	if closing:
		save_profile()
		module.close_overlay()
