extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _background_rect: TextureRect = null
var _reader_rabbit_sprite: Node2D = null
var _status_label: Label = null
var _help_panel: PanelContainer = null
var _portal_sprites: Dictionary = {}

var _portal_configs: Array[Dictionary] = [
	{
		"key": "sorter",
		"title": "Sorter",
		"scene_path": Scenes.SORTER_GAME,
		"sprite_id": 605,
		"audio_id": 601,
		"rect": Rect2(24, 90, 110, 140),
		"sprite_pos": Vector2(40, 110)
	},
	{
		"key": "label",
		"title": "Word Factory",
		"scene_path": Scenes.LABEL_GAME,
		"sprite_id": 607,
		"audio_id": 602,
		"rect": Rect2(144, 70, 110, 140),
		"sprite_pos": Vector2(160, 90)
	},
	{
		"key": "match",
		"title": "Match",
		"scene_path": Scenes.MATCH_GAME,
		"sprite_id": 608,
		"audio_id": 603,
		"rect": Rect2(264, 70, 110, 140),
		"sprite_pos": Vector2(280, 90)
	},
	{
		"key": "train",
		"title": "Train",
		"scene_path": Scenes.TRAIN_GAME,
		"sprite_id": 609,
		"audio_id": 604,
		"rect": Rect2(382, 90, 110, 140),
		"sprite_pos": Vector2(396, 110)
	}
]

func _ready():
	_build_background()
	_build_characters()
	_build_portals()
	_build_ui_overlay()
	SpeechQueue.play_sequence(["RR1_SND:600"])

func _build_background():
	_background_rect = TextureRect.new()
	_background_rect.name = "Background"
	_background_rect.texture = GameData.get_background_texture("RR1_256", 500)
	_background_rect.position = Vector2.ZERO
	_background_rect.size = Vector2(512, 384)
	_background_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background_rect)

func _build_characters():
	_reader_rabbit_sprite = ASEQ_SPRITE_SCENE.instantiate()
	_reader_rabbit_sprite.name = "ReaderRabbit"
	_reader_rabbit_sprite.position = Vector2(210, 220)
	if _reader_rabbit_sprite.load_sheet("RR1_256", 500):
		_reader_rabbit_sprite.play_track(0, true)
	add_child(_reader_rabbit_sprite)

func _build_portals():
	for config in _portal_configs:
		var portal_key = str(config["key"])
		var portal_rect: Rect2 = config["rect"]
		var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
		sprite_node.name = "PortalSprite_" + portal_key
		sprite_node.position = config["sprite_pos"]
		if sprite_node.load_sheet("RR1_256", int(config["sprite_id"])):
			sprite_node.show_cel(0)
		add_child(sprite_node)
		_portal_sprites[portal_key] = sprite_node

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

		var title_tag = Label.new()
		title_tag.text = str(config["title"])
		title_tag.position = Vector2(-portal_rect.size.x * 0.5, portal_rect.size.y * 0.5 - 18)
		title_tag.size = Vector2(portal_rect.size.x, 18)
		title_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_tag.add_theme_font_size_override("font_size", 11)
		title_tag.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72, 1.0))
		title_tag.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		area.add_child(title_tag)

		area.mouse_entered.connect(_on_portal_hovered.bind(config))
		area.mouse_exited.connect(_on_portal_exited.bind(config))
		area.input_event.connect(_on_portal_input.bind(config))

func _build_ui_overlay():
	var ui_layer = CanvasLayer.new()
	ui_layer.name = "HudLayer"
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 6)
	top_bar.size = Vector2(496, 24)
	top_bar.add_theme_constant_override("separation", 6)
	ui_layer.add_child(top_bar)

	_status_label = Label.new()
	_status_label.text = "Reader Rabbit 1 - Choose a Station"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_add_hud_button(top_bar, "Help", _toggle_help)
	_add_hud_button(top_bar, "ASEQ", func(): Scenes.goto(Scenes.ASEQ_VIEWER))
	_add_hud_button(top_bar, "Quit", func(): Scenes.quit())

	_help_panel = PanelContainer.new()
	_help_panel.visible = false
	_help_panel.position = Vector2(76, 86)
	_help_panel.size = Vector2(360, 200)
	ui_layer.add_child(_help_panel)

	var help_box = VBoxContainer.new()
	help_box.add_theme_constant_override("separation", 8)
	_help_panel.add_child(help_box)

	var help_title = Label.new()
	help_title.text = "Station Hub Help"
	help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_title.add_theme_font_size_override("font_size", 13)
	help_box.add_child(help_title)

	var help_body = Label.new()
	help_body.text = "Click one of the four stations to play:\n- Sorter: Sort words by letter rule\n- Word Factory: Build 3-letter CVC words\n- Match: Find matching picture and word pairs\n- Train: Build a 1-letter-change word train\n\nPress F1 for help or ESC to close."
	help_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_body.add_theme_font_size_override("font_size", 10)
	help_box.add_child(help_body)

	var close_btn = Button.new()
	close_btn.text = "Close"
	close_btn.add_theme_font_size_override("font_size", 10)
	close_btn.pressed.connect(func(): _help_panel.visible = false)
	help_box.add_child(close_btn)

func _add_hud_button(parent_node: Node, label_text: String, handler: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(handler)
	parent_node.add_child(button)
	return button

func _on_portal_hovered(config: Dictionary):
	var portal_key = str(config["key"])
	_status_label.text = "Enter " + str(config["title"])
	var sprite_node = _portal_sprites.get(portal_key)
	if sprite_node != null and sprite_node.get_track_count() > 0:
		sprite_node.play_track(0, true)
	SpeechQueue.play_sequence(["RR1_SND:" + str(config["audio_id"])])

func _on_portal_exited(config: Dictionary):
	var portal_key = str(config["key"])
	var sprite_node = _portal_sprites.get(portal_key)
	if sprite_node != null:
		sprite_node.stop()
		sprite_node.show_cel(0)
	_status_label.text = "Reader Rabbit 1 - Choose a Station"

func _on_portal_input(_viewport: Node, event: InputEvent, _shape_idx: int, config: Dictionary):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Scenes.goto(str(config["scene_path"]))

func _toggle_help():
	_help_panel.visible = not _help_panel.visible
	if _help_panel.visible:
		SpeechQueue.play_sequence(["POPUP:22000"])

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_toggle_help()
		elif event.keycode == KEY_ESCAPE and _help_panel.visible:
			_help_panel.visible = false
