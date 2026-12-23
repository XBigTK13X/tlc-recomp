extends Control

signal virtual_keyboard_requested(shown: bool)

const GameViewportContainer = preload("res://script/scene/host/game_viewport_container.gd")
const HINT_MARGIN_MINIMUM = 48.0
const HINT_BUTTON_MAXIMUM = 72.0
const HINT_BUTTON_INSET = 8.0

static func init_container() -> Control:
	return Control.new()

var game_id = ""
var module: TlcGameModule
var game_host: TlcGameHost
var viewport_container: SubViewportContainer
var stage: SubViewport
var hint_button: Button
var touch_hint_enabled = false
var virtual_keyboard_shown = false
var game_rect = Rect2()
var _pack: TlcPack
var _torn_down = false
var _exiting = false

func configure(arguments: Dictionary) -> void:
	game_id = str(arguments.get("game_id", ""))
	touch_hint_enabled = bool(arguments.get("force_touch_hint", DisplayServer.is_touchscreen_available()))

func _ready() -> void:
	Portal.Log.info("GameHost opening " + game_id)
	var background = ColorRect.new()
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	if not _start_game():
		_torn_down = true
		_return_to_launcher()

func _exit_tree() -> void:
	_teardown()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and game_host != null:
		Portal.Log.info("Application paused, pausing " + game_id)
		game_host.pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED and game_host != null:
		Portal.Log.info("Application resumed, resuming " + game_id)
		game_host.resume()

func on_back_requested() -> void:
	if module == null or _exiting:
		return
	if module.handle_back():
		return
	if module.back_exits_game():
		exit_game()
	else:
		send_key_to_game(KEY_ESCAPE)

func send_key_to_game(keycode: Key) -> void:
	if stage == null:
		return
	for pressed in [true, false]:
		var key_event = InputEventKey.new()
		key_event.keycode = keycode
		key_event.physical_keycode = keycode
		key_event.pressed = pressed
		stage.push_input(key_event)

func exit_game() -> void:
	if _exiting:
		return
	_exiting = true
	Portal.Log.info("Leaving " + game_id)
	_teardown()
	_return_to_launcher()

func _start_game() -> bool:
	var module_script = Portal.Registry.module_script(game_id)
	if module_script == null:
		Portal.Log.error("Game " + game_id + " has no playable registry entry")
		return false
	_pack = Portal.Registry.open_game(game_id)
	if _pack == null:
		return false
	var instance = module_script.new()
	if not instance is TlcGameModule:
		Portal.Log.error("Module for " + game_id + " does not extend TlcGameModule")
		if instance is Node:
			instance.free()
		_pack.close()
		return false
	module = instance
	module.name = "Module"
	_build_viewport(module.native_size())
	game_host = TlcGameHost.new(game_id, _pack, stage, module.native_size())
	add_child(game_host)
	game_host.text_entry_requested.connect(_on_text_entry_requested)
	_build_hint_button()
	resized.connect(_update_layout)
	_update_layout()
	stage.add_child(module)
	module.exit_requested.connect(exit_game)
	game_host.exit_requested.connect(exit_game)
	Portal.Settings.set_last_game_id(game_id)
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(true)
	module.start(game_host)
	return true

func _on_text_entry_requested(active: bool) -> void:
	if not touch_hint_enabled:
		return
	virtual_keyboard_shown = active
	virtual_keyboard_requested.emit(active)
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	if active:
		DisplayServer.virtual_keyboard_show("")
	else:
		DisplayServer.virtual_keyboard_hide()

func _build_viewport(native_size: Vector2i) -> void:
	viewport_container = GameViewportContainer.new()
	viewport_container.name = "GameViewportContainer"
	viewport_container.stretch = false
	viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(viewport_container)
	stage = SubViewport.new()
	stage.name = "Stage"
	stage.size = native_size
	stage.transparent_bg = false
	stage.snap_2d_transforms_to_pixel = true
	stage.snap_2d_vertices_to_pixel = true
	stage.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	stage.handle_input_locally = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(stage)
	viewport_container.size = Vector2(native_size)

func _build_hint_button() -> void:
	hint_button = Button.new()
	hint_button.name = "HintButton"
	hint_button.text = "?"
	hint_button.focus_mode = Control.FOCUS_NONE
	hint_button.visible = false
	hint_button.add_theme_font_size_override("font_size", 32)
	hint_button.pressed.connect(func(): send_key_to_game(KEY_F1))
	add_child(hint_button)

func _update_layout() -> void:
	if viewport_container == null:
		return
	var native_size = Vector2(stage.size)
	var area_size = size
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return
	var window_pixels_per_unit = _window_pixels_per_unit()
	var scale_factor = minf(area_size.x / native_size.x, area_size.y / native_size.y)
	if Portal.Settings.scaling_mode() == Portal.Settings.SCALING_MODE_INTEGER:
		var pixel_scale = maxf(1.0, floorf(scale_factor * window_pixels_per_unit))
		scale_factor = pixel_scale / window_pixels_per_unit
	var scaled_size = native_size * scale_factor
	var offset = ((area_size - scaled_size) * 0.5 * window_pixels_per_unit).round() / window_pixels_per_unit
	viewport_container.position = offset
	viewport_container.scale = Vector2(scale_factor, scale_factor)
	game_rect = Rect2(offset, scaled_size)
	if game_host != null:
		game_host.set_window_scale(scale_factor * window_pixels_per_unit)
	_place_hint_button()

func _place_hint_button() -> void:
	var side_margin = game_rect.position.x
	var top_margin = game_rect.position.y
	var margin = maxf(side_margin, top_margin)
	hint_button.visible = touch_hint_enabled and margin >= HINT_MARGIN_MINIMUM
	if not hint_button.visible:
		return
	var button_side = minf(margin - HINT_BUTTON_INSET * 2.0, HINT_BUTTON_MAXIMUM)
	hint_button.size = Vector2(button_side, button_side)
	if side_margin >= top_margin:
		hint_button.position = Vector2(game_rect.end.x + (side_margin - button_side) * 0.5, HINT_BUTTON_INSET + game_rect.position.y)
	else:
		hint_button.position = Vector2(game_rect.end.x - button_side, game_rect.end.y + (top_margin - button_side) * 0.5)

func _window_pixels_per_unit() -> float:
	var window = get_window()
	if window == null or size.x <= 0.0:
		return 1.0
	return float(window.size.x) / get_viewport_rect().size.x

func _teardown() -> void:
	if _torn_down:
		return
	_torn_down = true
	if module != null:
		module.shutdown()
	if game_host != null:
		game_host.stop()
	if viewport_container != null:
		viewport_container.queue_free()
	if _pack != null:
		_pack.close()
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(false)

func _return_to_launcher() -> void:
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
