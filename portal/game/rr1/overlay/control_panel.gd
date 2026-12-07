extends TlcControlPanel

const ControlPanelPages = preload("res://game/rr1/overlay/control_panel_pages.gd")

const EARS_HOTSPOT = Rect2i(382, 4, 67, 66)
const BODY_HOTSPOTS = [Rect2i(88, 4, 294, 367), Rect2i(55, 91, 34, 259), Rect2i(381, 68, 47, 299)]

var module: Rr1Module = null

func _init() -> void:
	super()
	frame_key = Rr1Assets.PANEL_FRAME
	frame_position = Rr1Assets.PANEL_FRAME_POSITION
	eyes_key = Rr1Assets.PANEL_MAT_EYES
	eyes_position = Rr1Assets.PANEL_MAT_EYES_POSITION
	eyes_hotspot = EARS_HOTSPOT
	body_hotspots = BODY_HOTSPOTS
	page_actor_position = Rr1Assets.PANEL_FRAME_POSITION

func enter() -> void:
	super()
	if not module.session.control_panel_opened_before:
		_play_first_open_line()

func close_panel_to_sign_in() -> void:
	module.session.save()
	_leave(module.close_overlay_and_show_sign_in)

func close_panel_to_station_hub() -> void:
	_leave(module.close_overlay_and_show_station_hub)

func close_panel_for_help() -> void:
	close_panel(module.play_help_on_base_screen)

func close_panel_for_quit() -> void:
	close_panel(module.open_quit_dialog)

func _main_page() -> TlcControlPanelPage:
	return ControlPanelPages.main_page(self)

func _request_close(after: Callable) -> void:
	module.close_overlay(after)

func _open_message(message_key: String, on_answer: Callable) -> void:
	module.open_message_dialog(message_key, false, on_answer)

func _play_first_open_line() -> void:
	module.session.control_panel_opened_before = true
	module.session.save()
	_busy = true
	if not await say_line(Rr1Assets.PANEL_FIRST_OPEN_LINE):
		return
	_busy = false
