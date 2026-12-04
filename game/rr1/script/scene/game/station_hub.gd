extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

var _background_rect: TextureRect = null
var _reader_rabbit_sprite: Node2D = null
var _popup_overlay: CanvasLayer = null
var _selected_portal_index: int = -1
var _hub_state: int = 0
var _music_enabled: bool = false

var _portal_configs: Array[Dictionary] = [
	{
		"key": "match",
		"title": "Matchup",
		"scene_path": Scenes.MATCH_GAME,
		"rect": Rect2(131, 14, 116, 162)
	},
	{
		"key": "sorter",
		"title": "Sorter",
		"scene_path": Scenes.SORTER_GAME,
		"rect": Rect2(267, 14, 116, 162)
	},
	{
		"key": "label",
		"title": "Labeler",
		"scene_path": Scenes.LABEL_GAME,
		"rect": Rect2(131, 206, 116, 162)
	},
	{
		"key": "train",
		"title": "Word Train",
		"scene_path": Scenes.TRAIN_GAME,
		"rect": Rect2(267, 206, 116, 162)
	}
]

func _ready():
	_build_background()
	_build_characters()
	_build_portals()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_popup_overlay.set_screen_palette(900)
	if not GameData.has_visited_station_hub:
		GameData.has_visited_station_hub = true
		_start_rabbit_speech("RR1_SND:916")
	else:
		_music_enabled = true
		SpeechQueue.play_sfx("RR1_SND:917", 1)

func _process(_delta: float):
	if _popup_overlay != null and _popup_overlay.is_open():
		return
	if _hub_state == 2:
		if not SpeechQueue.is_playing():
			_hub_state = 0
			if _reader_rabbit_sprite != null:
				_reader_rabbit_sprite.play_track(0, false)
			_music_enabled = true
			SpeechQueue.play_sfx("RR1_SND:917", 1)
	elif _music_enabled and not SpeechQueue.is_playing():
		SpeechQueue.play_sfx("RR1_SND:917", 1)

func _start_rabbit_speech(clip_key: String):
	SpeechQueue.stop_audio()
	_music_enabled = false
	_hub_state = 2
	SpeechQueue.play_speech(clip_key, 5)
	if _reader_rabbit_sprite != null:
		_reader_rabbit_sprite.resume()

func _build_background():
	_background_rect = TextureRect.new()
	_background_rect.name = "Background"
	_background_rect.texture = GameData.get_background_texture("RR1_256", 900)
	_background_rect.position = Vector2.ZERO
	_background_rect.size = Vector2(512, 384)
	_background_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background_rect)

func _build_characters():
	_reader_rabbit_sprite = ASEQ_SPRITE_SCENE.instantiate()
	_reader_rabbit_sprite.name = "ReaderRabbit"
	_reader_rabbit_sprite.position = Vector2(4, 34)
	add_child(_reader_rabbit_sprite)
	if _reader_rabbit_sprite.load_sheet("RR1_256", 900):
		_reader_rabbit_sprite.set_palette(900)
		_reader_rabbit_sprite.play_track(0, false)

	var help_area = Area2D.new()
	help_area.name = "HelpMouseArea"
	help_area.position = Vector2(440, 112) + Vector2(68, 102) * 0.5
	help_area.input_pickable = true
	add_child(help_area)
	var help_shape = RectangleShape2D.new()
	help_shape.size = Vector2(68, 102)
	var help_collision = CollisionShape2D.new()
	help_collision.shape = help_shape
	help_area.add_child(help_collision)
	help_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_open_control_panel()
		elif event is InputEventScreenTouch and event.pressed:
			_open_control_panel()
	)

func _open_control_panel():
	if _hub_state != 0:
		return
	SpeechQueue.stop_audio()
	_popup_overlay.open_menu()

func _build_portals():
	for portal_idx in range(_portal_configs.size()):
		var config: Dictionary = _portal_configs[portal_idx]
		var portal_key = str(config["key"])
		var portal_rect: Rect2 = config["rect"]

		var area = Area2D.new()
		area.name = "PortalArea_" + portal_key
		area.position = portal_rect.position + portal_rect.size * 0.5
		area.input_pickable = true
		add_child(area)

		var collision = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		shape.size = portal_rect.size
		collision.shape = shape
		area.add_child(collision)

		area.mouse_entered.connect(_on_portal_hovered.bind(portal_idx))
		area.input_event.connect(_on_portal_input.bind(portal_idx))

func _select_portal(portal_idx: int):
	if portal_idx < 0 or portal_idx >= _portal_configs.size():
		return
	_selected_portal_index = portal_idx

func _activate_portal(portal_idx: int):
	if portal_idx < 0 or portal_idx >= _portal_configs.size():
		return
	if _hub_state == 1:
		return
	_hub_state = 1
	var config: Dictionary = _portal_configs[portal_idx]
	SpeechQueue.stop_audio()
	Scenes.goto(str(config["scene_path"]))

func _on_portal_hovered(portal_idx: int):
	_selected_portal_index = portal_idx

func _on_portal_input(_viewport: Node, event: InputEvent, _shape_idx: int, portal_idx: int):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_activate_portal(portal_idx)
	elif event is InputEventScreenTouch and event.pressed:
		_activate_portal(portal_idx)

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_start_rabbit_speech("RR1_SND:915")
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			_open_control_panel()
		elif event.keycode == KEY_LEFT:
			var prev_idx = 0 if _selected_portal_index < 0 else (_selected_portal_index + _portal_configs.size() - 1) % _portal_configs.size()
			_select_portal(prev_idx)
		elif event.keycode == KEY_RIGHT:
			var next_idx = 0 if _selected_portal_index < 0 else (_selected_portal_index + 1) % _portal_configs.size()
			_select_portal(next_idx)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			if _selected_portal_index >= 0:
				_activate_portal(_selected_portal_index)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_activate_portal(event.keycode - KEY_1)
