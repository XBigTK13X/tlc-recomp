extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

var _background_rect: TextureRect = null
var _reader_rabbit_sprite: Node2D = null
var _popup_overlay: CanvasLayer = null
var _selected_portal_index: int = -1
var _pending_scene_path: String = ""

var _portal_configs: Array[Dictionary] = [
	{
		"key": "match",
		"title": "Matchup",
		"scene_path": Scenes.MATCH_GAME,
		"audio_id": 603,
		"rect": Rect2(131, 14, 116, 162)
	},
	{
		"key": "sorter",
		"title": "Sorter",
		"scene_path": Scenes.SORTER_GAME,
		"audio_id": 601,
		"rect": Rect2(267, 14, 116, 162)
	},
	{
		"key": "label",
		"title": "Labeler",
		"scene_path": Scenes.LABEL_GAME,
		"audio_id": 602,
		"rect": Rect2(131, 206, 116, 162)
	},
	{
		"key": "train",
		"title": "Word Train",
		"scene_path": Scenes.TRAIN_GAME,
		"audio_id": 604,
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
	SpeechQueue.play_sequence(["RR1_SND:600", "RR1_SND:900"])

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
	if _reader_rabbit_sprite.load_sheet("RR1_256", 900):
		_reader_rabbit_sprite.set_palette(900)
		_reader_rabbit_sprite.play_track(0, true)
	add_child(_reader_rabbit_sprite)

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
	help_area.mouse_entered.connect(func():
		SpeechQueue.play_if_idle(["POPUP:22000"])
	)
	help_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_popup_overlay.open_menu()
		elif event is InputEventScreenTouch and event.pressed:
			_popup_overlay.open_menu()
	)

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
	_on_portal_hovered(portal_idx)

func _activate_portal(portal_idx: int):
	if portal_idx < 0 or portal_idx >= _portal_configs.size():
		return
	if not _pending_scene_path.is_empty():
		return
	var config: Dictionary = _portal_configs[portal_idx]
	_pending_scene_path = str(config["scene_path"])
	var clip_key = "RR1_SND:" + str(config["audio_id"])
	if SpeechQueue.play_speech(clip_key, 3):
		SpeechQueue.queue_finished.connect(_on_portal_audio_finished, CONNECT_ONE_SHOT)
	else:
		_finish_portal_transition()

func _on_portal_audio_finished():
	_finish_portal_transition()

func _finish_portal_transition():
	if _pending_scene_path.is_empty():
		return
	var target_path = _pending_scene_path
	_pending_scene_path = ""
	Scenes.goto(target_path)

func _on_portal_hovered(portal_idx: int):
	var config: Dictionary = _portal_configs[portal_idx]
	_selected_portal_index = portal_idx
	SpeechQueue.play_if_idle(["RR1_SND:" + str(config["audio_id"])])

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
			_popup_overlay.open_help()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_menu()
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
