extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

var _background_rect: TextureRect = null
var _reader_rabbit_sprite: Node2D = null
var _popup_overlay: CanvasLayer = null
var _status_label: Label = null
var _profile_btn: Button = null
var _level_btn: Button = null
var _portal_badges: Dictionary = {}
var _selected_portal_index: int = -1
var _selected_skill_level: int = 1

var _portal_configs: Array[Dictionary] = [
	{
		"key": "match",
		"title": "Matchup",
		"scene_path": Scenes.MATCH_GAME,
		"audio_id": 603,
		"rect": Rect2(130, 14, 118, 162)
	},
	{
		"key": "sorter",
		"title": "Sorter",
		"scene_path": Scenes.SORTER_GAME,
		"audio_id": 601,
		"rect": Rect2(266, 14, 118, 162)
	},
	{
		"key": "label",
		"title": "Labeler",
		"scene_path": Scenes.LABEL_GAME,
		"audio_id": 602,
		"rect": Rect2(130, 206, 118, 162)
	},
	{
		"key": "train",
		"title": "Word Train",
		"scene_path": Scenes.TRAIN_GAME,
		"audio_id": 604,
		"rect": Rect2(266, 206, 118, 162)
	}
]

func _ready():
	_selected_skill_level = GameData.get_skill_level("sorter")
	_build_background()
	_build_characters()
	_build_portals()
	_build_ui_overlay()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_popup_overlay.level_selected.connect(func(new_level: int):
		_selected_skill_level = new_level
		_refresh_profile_and_badges()
	)
	_refresh_profile_and_badges()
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
		_reader_rabbit_sprite.play_track(0, true)
	add_child(_reader_rabbit_sprite)

	var help_area = Area2D.new()
	help_area.name = "HelpMouseArea"
	help_area.position = Vector2(472, 160)
	help_area.input_pickable = true
	add_child(help_area)
	var help_shape = RectangleShape2D.new()
	help_shape.size = Vector2(64, 108)
	var help_collision = CollisionShape2D.new()
	help_collision.shape = help_shape
	help_area.add_child(help_collision)
	help_area.mouse_entered.connect(func():
		_status_label.text = "Options & Help (F1)"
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

		var badge_tag = Label.new()
		badge_tag.position = Vector2(-portal_rect.size.x * 0.5, portal_rect.size.y * 0.5 - 14)
		badge_tag.size = Vector2(portal_rect.size.x, 14)
		badge_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_tag.add_theme_font_size_override("font_size", 9)
		badge_tag.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72, 1.0))
		badge_tag.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		area.add_child(badge_tag)
		_portal_badges[portal_key] = badge_tag

		area.mouse_entered.connect(_on_portal_hovered.bind(portal_idx))
		area.mouse_exited.connect(_on_portal_exited.bind(portal_idx))
		area.input_event.connect(_on_portal_input.bind(portal_idx))

func _build_ui_overlay():
	var ui_layer = CanvasLayer.new()
	ui_layer.name = "HudLayer"
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 2)
	top_bar.size = Vector2(496, 20)
	top_bar.add_theme_constant_override("separation", 4)
	ui_layer.add_child(top_bar)

	_status_label = Label.new()
	_status_label.text = "Reader Rabbit 1 - Choose an Activity"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_profile_btn = _add_hud_button(top_bar, "Player 1", func(): Scenes.goto(Scenes.SIGN_IN_SCREEN))
	_level_btn = _add_hud_button(top_bar, "Lvl 1", func(): _popup_overlay.open_levels())
	_add_hud_button(top_bar, "Menu", func(): _popup_overlay.open_menu())
	_add_hud_button(top_bar, "Help", func(): _popup_overlay.open_help())
	_add_hud_button(top_bar, "Quit", func(): _popup_overlay.open_quit())

func _add_hud_button(parent_node: Node, label_text: String, handler: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.add_theme_font_size_override("font_size", 9)
	button.pressed.connect(handler)
	parent_node.add_child(button)
	return button

func _refresh_profile_and_badges():
	_profile_btn.text = GameData.get_active_profile_name()
	_level_btn.text = "Lvl " + str(_selected_skill_level)
	for config in _portal_configs:
		var portal_key = str(config["key"])
		var rounds = GameData.get_completed_rounds(portal_key)
		var lvl = GameData.get_skill_level(portal_key)
		var badge: Label = _portal_badges.get(portal_key)
		if badge != null:
			badge.text = "L%d | %d done" % [lvl, rounds]

func _select_portal(portal_idx: int):
	if portal_idx < 0 or portal_idx >= _portal_configs.size():
		return
	if _selected_portal_index >= 0 and _selected_portal_index != portal_idx:
		_on_portal_exited(_selected_portal_index)
	_selected_portal_index = portal_idx
	_on_portal_hovered(portal_idx)

func _activate_portal(portal_idx: int):
	if portal_idx < 0 or portal_idx >= _portal_configs.size():
		return
	var config: Dictionary = _portal_configs[portal_idx]
	Scenes.goto(str(config["scene_path"]))

func _on_portal_hovered(portal_idx: int):
	var config: Dictionary = _portal_configs[portal_idx]
	_selected_portal_index = portal_idx
	_status_label.text = "Enter " + str(config["title"])
	SpeechQueue.play_sequence(["RR1_SND:" + str(config["audio_id"])])

func _on_portal_exited(_portal_idx: int):
	_status_label.text = "Reader Rabbit 1 - Choose an Activity"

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
			_popup_overlay.open_quit()
		elif event.keycode == KEY_LEFT:
			var prev_idx = 0 if _selected_portal_index < 0 else (_selected_portal_index + _portal_configs.size() - 1) % _portal_configs.size()
			_select_portal(prev_idx)
		elif event.keycode == KEY_RIGHT:
			var next_idx = 0 if _selected_portal_index < 0 else (_selected_portal_index + 1) % _portal_configs.size()
			_select_portal(next_idx)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if _selected_portal_index >= 0:
				_activate_portal(_selected_portal_index)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_activate_portal(event.keycode - KEY_1)
