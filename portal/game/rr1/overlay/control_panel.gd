extends Rr1Screen

signal message_closed

const ControlPanelPage = preload("res://game/rr1/overlay/control_panel_page.gd")
const ControlPanelPages = preload("res://game/rr1/overlay/control_panel_pages.gd")

const FRAME_LAYER = 5
const EYES_LAYER = 10
const BUTTON_LAYER = 10
const CLOSE_SPOT = "close"
const EARS_SPOT = "ears"
const BLOCK_SPOT = "block"
const BUTTON_SPOT_PREFIX = "button_"
const EARS_HOTSPOT = Rect2i(382, 4, 67, 66)
const BODY_HOTSPOTS = [Rect2i(88, 4, 294, 367), Rect2i(55, 91, 34, 259), Rect2i(381, 68, 47, 299)]
const TICKS_PER_SECOND = 10
const FIRST_BLINK_SECONDS = 5
const BLINK_SECONDS_MIN = 5
const BLINK_SECONDS_SPREAD = 3

var context = ""
var frame: TlcActor = null
var eyes: TlcActor = null
var pages: Array = []
var _busy = false
var _closing = false
var _pressed_button = null
var _ticks_until_blink = FIRST_BLINK_SECONDS * TICKS_PER_SECOND

func _init() -> void:
	freezes_screens_below = true

func enter() -> void:
	frame = create_placed_actor(Rr1Assets.PANEL_FRAME, FRAME_LAYER, Rr1Assets.PANEL_FRAME_POSITION)
	frame.show_still(Rr1Assets.SheetTrack.FIRST)
	eyes = create_placed_actor(Rr1Assets.PANEL_MAT_EYES, EYES_LAYER, Rr1Assets.PANEL_MAT_EYES_POSITION)
	hotspots.add_rect(CLOSE_SPOT, FULL_SCREEN)
	for rect in BODY_HOTSPOTS:
		hotspots.add_rect(BLOCK_SPOT, rect)
	hotspots.add_rect(EARS_SPOT, EARS_HOTSPOT)
	open_page(ControlPanelPages.main_page(self))
	if not module.session.control_panel_opened_before:
		_play_first_open_line()

func exit() -> void:
	if not pages.is_empty():
		_tear_down(pages.back())

func on_tick() -> void:
	_ticks_until_blink -= 1
	if _ticks_until_blink <= 0:
		eyes.play(Rr1Assets.SheetTrack.FIRST)
		_ticks_until_blink = (BLINK_SECONDS_MIN + stage.random.randi_range(0, BLINK_SECONDS_SPREAD)) * TICKS_PER_SECOND
	if _pressed_button != null and _pressed_button.actor.state == TlcActor.ActorState.HELD and not sound_channel().is_playing():
		var button = _pressed_button
		_pressed_button = null
		_run_action(button)

func on_hotspot(spot_name: String) -> void:
	if not is_idle():
		return
	if spot_name == CLOSE_SPOT or spot_name == EARS_SPOT:
		close_panel()
	elif spot_name.begins_with(BUTTON_SPOT_PREFIX):
		var page = pages.back()
		_press(page.buttons[int(spot_name.trim_prefix(BUTTON_SPOT_PREFIX))])

func is_idle() -> bool:
	return not _busy and not _closing

func current_page():
	return pages.back() if not pages.is_empty() else null

func open_page(page) -> void:
	if not pages.is_empty():
		_tear_down(pages.back())
	pages.append(page)
	_build(page)

func swap_page(page) -> void:
	_tear_down(pages.pop_back())
	pages.append(page)
	_build(page)

func close_page() -> void:
	_tear_down(pages.pop_back())
	if pages.is_empty():
		close_panel()
	else:
		_build(pages.back())

func close_panel(after: Callable = Callable()) -> void:
	_leave(func(): module.close_overlay(after))

func close_panel_to_sign_in() -> void:
	module.session.save()
	_leave(module.close_overlay_and_show_sign_in)

func close_panel_to_station_hub() -> void:
	_leave(module.close_overlay_and_show_station_hub)

func close_panel_for_help() -> void:
	close_panel(module.play_help_on_base_screen)

func close_panel_for_quit() -> void:
	close_panel(module.open_quit_dialog)

func show_message(message_key: String) -> bool:
	module.open_message_dialog(message_key, false, func(_accepted): message_closed.emit())
	return await sequence.until_signal(message_closed)

func set_button_track(button, track: int) -> void:
	button.track = track
	if button.actor != null:
		button.actor.select_track(track)

func create_page_actor(sheet_key: String, layer: int) -> TlcActor:
	var actor = create_placed_actor(sheet_key, layer, Rr1Assets.PANEL_FRAME_POSITION)
	actor.show_still(Rr1Assets.SheetTrack.FIRST)
	var page = current_page()
	if page != null:
		page.actors.append(actor)
	return actor

func release_page_actor(actor: TlcActor) -> void:
	var page = current_page()
	if page != null:
		page.actors.erase(actor)
	release_actor(actor)

func _leave(request: Callable) -> void:
	if _closing:
		return
	_closing = true
	request.call()

func _build(page) -> void:
	page.built = true
	if page.on_enter.is_valid():
		page.on_enter.call()
	for ii in page.buttons.size():
		var button = page.buttons[ii]
		button.actor = create_placed_actor(button.sheet_key, BUTTON_LAYER, button.position)
		button.actor.show_still(button.track)
		hotspots.add_rect(BUTTON_SPOT_PREFIX + str(ii), _first_cel_rect(button.actor))

func _tear_down(page) -> void:
	if not page.built:
		return
	page.built = false
	for ii in page.buttons.size():
		hotspots.remove(BUTTON_SPOT_PREFIX + str(ii))
		release_actor(page.buttons[ii].actor)
		page.buttons[ii].actor = null
	for actor in page.actors:
		release_actor(actor)
	page.actors.clear()
	if page.on_exit.is_valid():
		page.on_exit.call()

func _first_cel_rect(actor: TlcActor) -> Rect2i:
	for event in actor.sheet.track(Rr1Assets.SheetTrack.FIRST):
		if event.is_cel():
			return Rect2i(actor.base_position + Vector2i(event.offset_x, event.offset_y), actor.sheet.cel_size(FIRST_CEL))
	return Rect2i(actor.base_position, actor.sheet.cel_size(FIRST_CEL))

func _press(button) -> void:
	_busy = true
	_pressed_button = button
	button.actor.resume()
	if button.name_sound != "":
		start_line(button.name_sound)

func _run_action(button) -> void:
	if button.action.is_valid():
		await button.action.call(button)
	_busy = false

func _play_first_open_line() -> void:
	module.session.control_panel_opened_before = true
	module.session.save()
	_busy = true
	if not await say_line(Rr1Assets.PANEL_FIRST_OPEN_LINE):
		return
	_busy = false
