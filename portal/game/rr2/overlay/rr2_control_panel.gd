extends TlcControlPanel

const MainPage = preload("res://game/rr2/overlay/rr2_panel_main_page.gd")

const CANCEL_KEY_SPOT = "cancel_panel"

var module: Rr2Module = null
var levels_cancelled = false
var _level_snapshot: Dictionary = {}

func _init() -> void:
	super()
	frame_key = Rr2Assets.PANEL_FRAME
	frame_position = Rr2Assets.PANEL_FRAME_POSITION
	eyes_key = Rr2Assets.PANEL_CORNER_EYES
	eyes_position = Rr2Assets.PANEL_CORNER_EYES_POSITION
	eyes_hotspot = Rr2Assets.PANEL_EYES_SPOT
	body_hotspots = Rr2Assets.PANEL_BODY_SPOTS

func enter() -> void:
	stop_sound()
	for activity in Rr2Session.ACTIVITIES:
		_level_snapshot[activity] = module.level(activity)
	super()
	hotspots.bind_key(KEY_ESCAPE, CANCEL_KEY_SPOT)
	if not module.session.control_panel_opened_before(module.session.active_profile):
		_play_first_open_lines()

func on_hotspot(spot_name: String) -> void:
	if spot_name != CANCEL_KEY_SPOT:
		super(spot_name)
	elif is_idle():
		_cancel_level_changes()
		close_panel()

func create_page_actor_at(sheet_key: String, layer: int, base_position: Vector2i) -> TlcActor:
	page_actor_position = base_position
	return create_page_actor(sheet_key, layer)

func close_panel_to_sign_in() -> void:
	module.session.save()
	_leave(module.show_sign_in)

func close_panel_to_main_menu() -> void:
	_leave(module.show_main_menu)

func close_panel_for_help() -> void:
	close_panel(module.play_help_on_base_screen)

func close_panel_for_quit() -> void:
	close_panel(module.open_quit_dialog)

func _main_page() -> TlcControlPanelPage:
	return MainPage.create(self)

func _request_close(after: Callable) -> void:
	var game = module
	var activity = context
	var level_before = _level_snapshot.get(activity)
	game.close_overlay(func():
		if level_before != null and game.level(activity) != level_before:
			game.restart_level_on_base_screen()
		if after.is_valid():
			after.call())

func _open_message(message_key: String, on_answer: Callable) -> void:
	module.open_message_dialog(message_key, false, on_answer)

func _cancel_level_changes() -> void:
	levels_cancelled = true
	var session = module.session
	for activity in Rr2Session.ACTIVITIES:
		session.set_level(session.active_profile, activity, _level_snapshot[activity])
	session.save()

func _play_first_open_lines() -> void:
	module.session.mark_control_panel_opened(module.session.active_profile)
	module.session.save()
	_busy = true
	for line in Rr2Assets.PANEL_FIRST_OPEN_SPEECH:
		if not await say_line(line):
			return
	_busy = false
