class_name TlcShellModule
extends TlcGameModule

var host: TlcGameHost = null
var stage: TlcStage = null
var flow: TlcScreenFlow = null
var _pending_change = Callable()
var _shut_down = false
var _leaving = false

func start_shell(game_host: TlcGameHost) -> void:
	host = game_host
	stage = TlcStage.create(host.pack)
	stage.native_size = host.native_size
	stage.sound_channel = host.sound
	stage.attach_clock(host.clock)
	add_child(stage)
	flow = TlcScreenFlow.create(stage, host.clock)
	add_child(flow)
	host.clock.ticked.connect(_on_ticked)

func shutdown() -> void:
	if _shut_down:
		return
	_shut_down = true
	_pending_change = Callable()
	if host != null and host.clock.ticked.is_connected(_on_ticked):
		host.clock.ticked.disconnect(_on_ticked)
	if flow != null:
		flow.close_all()
	_save_state()
	if stage != null:
		stage.detach_clock()

func close_overlay(after: Callable = Callable()) -> void:
	_request(func():
		flow.pop_overlay()
		if after.is_valid():
			after.call())

func leave_game() -> void:
	_request(_emit_exit)
	_leaving = true

func can_toggle_options() -> bool:
	if flow == null or _shut_down or _leaving or has_pending_change():
		return false
	var top = flow.top_screen() as TlcShellScreen
	return top != null and top.can_toggle_options()

func toggle_options() -> void:
	if can_toggle_options():
		(flow.top_screen() as TlcShellScreen).toggle_options()

func zone_at(point: Vector2i) -> String:
	var top = flow.top_screen() if flow != null else null
	return top.zone_at(point) if top != null else ""

func press_options_chord() -> void:
	for pressed in [true, false]:
		var event = InputEventKey.new()
		event.keycode = KEY_P
		event.ctrl_pressed = true
		event.pressed = pressed
		flow.handle_input(event)

func has_pending_change() -> bool:
	return _pending_change.is_valid()

func _save_state() -> void:
	pass

func _request(change: Callable) -> void:
	if _shut_down or _leaving:
		return
	_pending_change = change

func _emit_exit() -> void:
	_save_state()
	exit_requested.emit()

func _on_ticked(_tick_index: int) -> void:
	if not _pending_change.is_valid():
		return
	var change = _pending_change
	_pending_change = Callable()
	change.call()
