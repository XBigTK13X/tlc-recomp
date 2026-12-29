class_name TlcScreenFlow
extends Node

signal screen_changed(screen: TlcScreen)

const OVERLAY_LAYER_STRIDE = 1000

var stage: TlcStage = null
var clock: TlcClock = null
var _base: TlcScreen = null
var _overlays: Array[TlcScreen] = []
var _transitioning = false
var _queued_changes: Array[Callable] = []

static func create(flow_stage: TlcStage, flow_clock: TlcClock) -> TlcScreenFlow:
	var flow = TlcScreenFlow.new()
	flow.name = "TlcScreenFlow"
	flow.stage = flow_stage
	flow.clock = flow_clock
	flow_clock.ticked.connect(flow._on_ticked)
	flow_clock.advanced.connect(flow._on_advanced)
	flow_clock.paused.connect(flow.release_held_controls)
	return flow

func base_screen() -> TlcScreen:
	return _base

func overlays() -> Array[TlcScreen]:
	return _overlays

func top_screen() -> TlcScreen:
	if not _overlays.is_empty():
		return _overlays.back()
	return _base

func goto(screen: TlcScreen) -> void:
	if _transitioning:
		_queued_changes.append(goto.bind(screen))
		return
	_transitioning = true
	while not _overlays.is_empty():
		_close(_overlays.pop_back())
	if _base != null:
		var previous = _base
		_base = null
		_close(previous)
	_base = screen
	_open(screen)
	_finish_transition()

func push_overlay(overlay: TlcScreen) -> void:
	if _transitioning:
		_queued_changes.append(push_overlay.bind(overlay))
		return
	_transitioning = true
	release_held_controls()
	_overlays.append(overlay)
	overlay.layer_base = _overlays.size() * OVERLAY_LAYER_STRIDE
	stage.open_overlay_layer(overlay.layer_base)
	_open(overlay)
	_apply_freezing()
	_finish_transition()

func pop_overlay() -> void:
	if _transitioning:
		_queued_changes.append(pop_overlay)
		return
	if _overlays.is_empty():
		return
	_transitioning = true
	_close(_overlays.pop_back())
	_apply_freezing()
	_finish_transition()

func close_all() -> void:
	if _transitioning:
		_queued_changes.append(close_all)
		return
	_transitioning = true
	while not _overlays.is_empty():
		_close(_overlays.pop_back())
	if _base != null:
		var previous = _base
		_base = null
		_close(previous)
	_finish_transition()

func handle_input(event: InputEvent) -> bool:
	var screen = top_screen()
	if screen == null or _transitioning:
		return false
	if event is InputEventKey:
		if not event.pressed:
			var released_keycode = _keycode_of(event)
			screen.held_controls.release_key(released_keycode)
			if is_instance_valid(screen) and screen == top_screen():
				screen.on_key_released(released_keycode)
			return false
		screen.held_controls.press_key(_keycode_of(event))
	elif screen.held_controls.handle_pointer(event):
		return true
	if not is_instance_valid(screen) or screen != top_screen():
		return true
	if event is InputEventMouse and screen.on_pointer(event):
		return true
	if event is InputEventKey and screen.on_key_event(event):
		return true
	if screen.hotspots.handle_input(event):
		return true
	if event is InputEventKey and not event.echo:
		screen.on_key(_keycode_of(event))
		if event.unicode != 0 and is_instance_valid(screen) and screen == top_screen():
			screen.on_character(String.chr(event.unicode))
		return true
	return false

func release_held_controls() -> void:
	var holds_changes = not _transitioning
	_transitioning = true
	var screens: Array[TlcScreen] = []
	if _base != null:
		screens.append(_base)
	screens.append_array(_overlays)
	for screen in screens:
		screen.held_controls.release_all()
	if holds_changes:
		_finish_transition()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED]:
		release_held_controls()

static func _keycode_of(event: InputEventKey) -> Key:
	if (event.keycode != KEY_NONE and event.keycode != KEY_UNKNOWN) or event.unicode == 0:
		return event.keycode
	return String.chr(event.unicode).to_upper().unicode_at(0) as Key

func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()

func _on_ticked(_tick_index: int) -> void:
	for screen in _ticking_screens():
		if is_instance_valid(screen) and (screen == _base or _overlays.has(screen)):
			screen.on_tick()

func _on_advanced(milliseconds: int) -> void:
	var holds_changes = not _transitioning
	_transitioning = true
	for screen in _ticking_screens():
		screen.on_advance(milliseconds)
	if holds_changes:
		_finish_transition()

func _ticking_screens() -> Array[TlcScreen]:
	var screens: Array[TlcScreen] = []
	var stack: Array[TlcScreen] = []
	if _base != null:
		stack.append(_base)
	stack.append_array(_overlays)
	for ii in range(stack.size() - 1, -1, -1):
		screens.push_front(stack[ii])
		if stack[ii].freezes_screens_below:
			break
	return screens

func _apply_freezing() -> void:
	var ticking = _ticking_screens()
	if _base != null:
		_base.set_frozen(not ticking.has(_base))
	for overlay in _overlays:
		overlay.set_frozen(not ticking.has(overlay))

func _open(screen: TlcScreen) -> void:
	screen.flow = self
	screen.stage = stage
	screen.sequence = TlcSequence.create(clock, stage.sound_channel)
	screen.hotspots = TlcHotspotLayer.new()
	screen.hotspots.activated.connect(screen.on_hotspot)
	screen.held_controls = TlcHeldControls.new()
	add_child(screen)
	screen.enter()
	screen_changed.emit(screen)

func _close(screen: TlcScreen) -> void:
	screen.sequence.cancel()
	screen.held_controls.clear()
	screen.exit()
	screen.hotspots.clear()
	screen.release_owned_nodes()
	if screen.layer_base > 0:
		stage.close_overlay_layer(screen.layer_base)
	remove_child(screen)
	screen.free()

func _finish_transition() -> void:
	_transitioning = false
	while not _queued_changes.is_empty() and not _transitioning:
		var change: Callable = _queued_changes.pop_front()
		change.call()
