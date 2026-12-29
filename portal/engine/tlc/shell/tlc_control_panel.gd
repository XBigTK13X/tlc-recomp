class_name TlcControlPanel
extends TlcShellScreen

signal message_closed

const FRAME_LAYER = 5
const EYES_LAYER = 10
const BUTTON_LAYER = 10
const CLOSE_SPOT = "close"
const EARS_SPOT = "ears"
const BLOCK_SPOT = "block"
const BUTTON_SPOT_PREFIX = "button_"
const TICKS_PER_SECOND = 10
const FIRST_BLINK_SECONDS = 5
const BLINK_SECONDS_MIN = 5
const BLINK_SECONDS_SPREAD = 3

var frame_key = ""
var frame_position = Vector2i.ZERO
var eyes_key = ""
var eyes_position = Vector2i.ZERO
var eyes_hotspot = Rect2i()
var body_hotspots: Array = []
var page_actor_position = Vector2i.ZERO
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
	frame = create_still_actor(frame_key, FRAME_LAYER, frame_position)
	eyes = create_placed_actor(eyes_key, EYES_LAYER, eyes_position)
	hotspots.add_rect(CLOSE_SPOT, full_screen())
	for rect in body_hotspots:
		hotspots.add_rect(BLOCK_SPOT, rect)
	hotspots.add_rect(EARS_SPOT, eyes_hotspot)
	open_page(_main_page())

func exit() -> void:
	if not pages.is_empty():
		_tear_down(pages.back())

func on_tick() -> void:
	_ticks_until_blink -= 1
	if _ticks_until_blink <= 0:
		eyes.play(FIRST_TRACK)
		_ticks_until_blink = (BLINK_SECONDS_MIN + stage.random.randi_range(0, BLINK_SECONDS_SPREAD)) * TICKS_PER_SECOND
	if _pressed_button != null and _pressed_button.actor.state == TlcActor.ActorState.HELD and not sound_channel().is_playing():
		var button = _pressed_button
		_pressed_button = null
		_run_action(button)

func inert_spots() -> Array:
	return [BLOCK_SPOT]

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

func can_toggle_options() -> bool:
	return is_idle()

func toggle_options() -> void:
	close_panel()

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
	_leave(func(): _request_close(after))

func show_message(message_key: String) -> bool:
	_open_message(message_key, func(_accepted): message_closed.emit())
	return await sequence.until_signal(message_closed)

func set_button_track(button, track: int) -> void:
	button.track = track
	if button.actor != null:
		button.actor.select_track(track)

func create_page_actor(sheet_key: String, layer: int) -> TlcActor:
	var actor = create_still_actor(sheet_key, layer, page_actor_position)
	var page = current_page()
	if page != null:
		page.actors.append(actor)
	return actor

func release_page_actor(actor: TlcActor) -> void:
	var page = current_page()
	if page != null:
		page.actors.erase(actor)
	release_actor(actor)

func _main_page() -> TlcControlPanelPage:
	return TlcControlPanelPage.new()

func _request_close(_after: Callable) -> void:
	pass

func _open_message(_message_key: String, _on_answer: Callable) -> void:
	pass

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
	for event in actor.sheet.track(FIRST_TRACK):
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
