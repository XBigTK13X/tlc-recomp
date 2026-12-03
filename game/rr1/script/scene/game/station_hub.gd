extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _background_rect: TextureRect = null
var _reader_rabbit_sprite: Node2D = null
var _status_label: Label = null
var _help_panel: PanelContainer = null
var _quit_panel: PanelContainer = null
var _profile_panel: PanelContainer = null
var _profile_input: LineEdit = null
var _profile_btn: Button = null
var _level_btn: Button = null
var _portal_sprites: Dictionary = {}
var _portal_badges: Dictionary = {}
var _selected_portal_index: int = -1
var _selected_skill_level: int = 1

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
	_selected_skill_level = GameData.get_skill_level("sorter")
	_build_background()
	_build_characters()
	_build_portals()
	_build_ui_overlay()
	_refresh_profile_and_badges()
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
	_reader_rabbit_sprite.position = Vector2(180, 220)
	if _reader_rabbit_sprite.load_sheet("RR1_256", 500):
		_reader_rabbit_sprite.play_track(0, true)
	add_child(_reader_rabbit_sprite)

func _build_portals():
	for portal_idx in range(_portal_configs.size()):
		var config: Dictionary = _portal_configs[portal_idx]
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
		title_tag.position = Vector2(-portal_rect.size.x * 0.5, portal_rect.size.y * 0.5 - 24)
		title_tag.size = Vector2(portal_rect.size.x, 16)
		title_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_tag.add_theme_font_size_override("font_size", 11)
		title_tag.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72, 1.0))
		title_tag.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		area.add_child(title_tag)

		var badge_tag = Label.new()
		badge_tag.position = Vector2(-portal_rect.size.x * 0.5, portal_rect.size.y * 0.5 - 10)
		badge_tag.size = Vector2(portal_rect.size.x, 14)
		badge_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_tag.add_theme_font_size_override("font_size", 9)
		badge_tag.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0, 1.0))
		badge_tag.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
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
	top_bar.position = Vector2(8, 6)
	top_bar.size = Vector2(496, 24)
	top_bar.add_theme_constant_override("separation", 4)
	ui_layer.add_child(top_bar)

	_status_label = Label.new()
	_status_label.text = "Reader Rabbit 1 - Choose a Station"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_profile_btn = _add_hud_button(top_bar, "Player 1", _cycle_or_edit_profile)
	_level_btn = _add_hud_button(top_bar, "Lvl 1", _cycle_skill_level)
	_add_hud_button(top_bar, "Help", _toggle_help)
	_add_hud_button(top_bar, "Full", func(): GameData.toggle_fullscreen())
	_add_hud_button(top_bar, "ASEQ", func(): Scenes.goto(Scenes.ASEQ_VIEWER))
	_add_hud_button(top_bar, "Quit", _show_quit_dialog)

	_build_help_panel(ui_layer)
	_build_quit_panel(ui_layer)
	_build_profile_panel(ui_layer)

func _build_help_panel(ui_layer: CanvasLayer):
	_help_panel = PanelContainer.new()
	_help_panel.visible = false
	_help_panel.position = Vector2(66, 76)
	_help_panel.size = Vector2(380, 224)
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
	help_body.text = "Select a station with mouse, touch, or keys 1-4 (Left/Right + Enter):\n1. Sorter: Keep words matching the letter rule (5 to win)\n2. Word Factory: Build 3 CVC words using letter tiles\n3. Match: Find 6 matching picture, word, or rhyme pairs\n4. Train: Build a 4-word train changing 1 letter at a time\n\nF1: Help | F11: Fullscreen | ESC: Quit"
	help_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_body.add_theme_font_size_override("font_size", 10)
	help_box.add_child(help_body)

	var close_btn = Button.new()
	close_btn.text = "Close"
	close_btn.add_theme_font_size_override("font_size", 10)
	close_btn.pressed.connect(func(): _help_panel.visible = false)
	help_box.add_child(close_btn)

func _build_quit_panel(ui_layer: CanvasLayer):
	_quit_panel = PanelContainer.new()
	_quit_panel.visible = false
	_quit_panel.position = Vector2(136, 126)
	_quit_panel.size = Vector2(240, 120)
	ui_layer.add_child(_quit_panel)

	var quit_box = VBoxContainer.new()
	quit_box.add_theme_constant_override("separation", 12)
	_quit_panel.add_child(quit_box)

	var quit_label = Label.new()
	quit_label.text = "Leave Reader Rabbit 1?"
	quit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quit_label.add_theme_font_size_override("font_size", 13)
	quit_box.add_child(quit_label)

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	quit_box.add_child(btn_row)

	var yes_btn = Button.new()
	yes_btn.text = "Yes, Quit"
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes_btn.add_theme_font_size_override("font_size", 11)
	yes_btn.pressed.connect(func():
		GameData.write_save_data()
		Scenes.quit()
	)
	btn_row.add_child(yes_btn)

	var no_btn = Button.new()
	no_btn.text = "Stay"
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no_btn.add_theme_font_size_override("font_size", 11)
	no_btn.pressed.connect(func(): _quit_panel.visible = false)
	btn_row.add_child(no_btn)

func _build_profile_panel(ui_layer: CanvasLayer):
	_profile_panel = PanelContainer.new()
	_profile_panel.visible = false
	_profile_panel.position = Vector2(116, 108)
	_profile_panel.size = Vector2(280, 150)
	ui_layer.add_child(_profile_panel)

	var profile_box = VBoxContainer.new()
	profile_box.add_theme_constant_override("separation", 8)
	_profile_panel.add_child(profile_box)

	var title = Label.new()
	title.text = "Player Profile"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	profile_box.add_child(title)

	_profile_input = LineEdit.new()
	_profile_input.placeholder_text = "Enter player name..."
	_profile_input.text = GameData.get_active_profile_name()
	profile_box.add_child(_profile_input)

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	profile_box.add_child(btn_row)

	var save_btn = Button.new()
	save_btn.text = "Use Profile"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.add_theme_font_size_override("font_size", 10)
	save_btn.pressed.connect(func():
		GameData.set_active_profile(_profile_input.text)
		_profile_panel.visible = false
		_refresh_profile_and_badges()
	)
	btn_row.add_child(save_btn)

	var next_btn = Button.new()
	next_btn.text = "Switch Saved"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.add_theme_font_size_override("font_size", 10)
	next_btn.pressed.connect(_switch_to_next_profile)
	btn_row.add_child(next_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "Close"
	cancel_btn.add_theme_font_size_override("font_size", 10)
	cancel_btn.pressed.connect(func(): _profile_panel.visible = false)
	profile_box.add_child(cancel_btn)

func _add_hud_button(parent_node: Node, label_text: String, handler: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.add_theme_font_size_override("font_size", 10)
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

func _cycle_or_edit_profile():
	_profile_input.text = GameData.get_active_profile_name()
	_profile_panel.visible = not _profile_panel.visible
	_help_panel.visible = false
	_quit_panel.visible = false

func _switch_to_next_profile():
	var names = GameData.get_profile_names()
	if names.is_empty():
		return
	var current_idx = names.find(GameData.get_active_profile_name())
	var next_idx = (current_idx + 1) % names.size()
	GameData.set_active_profile(names[next_idx])
	_profile_input.text = names[next_idx]
	_refresh_profile_and_badges()

func _cycle_skill_level():
	_selected_skill_level = (_selected_skill_level % 4) + 1
	for config in _portal_configs:
		GameData.set_skill_level(str(config["key"]), _selected_skill_level)
	_refresh_profile_and_badges()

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
	var portal_key = str(config["key"])
	_selected_portal_index = portal_idx
	_status_label.text = "Enter " + str(config["title"])
	var sprite_node = _portal_sprites.get(portal_key)
	if sprite_node != null and sprite_node.get_track_count() > 0:
		sprite_node.play_track(0, true)
	SpeechQueue.play_sequence(["RR1_SND:" + str(config["audio_id"])])

func _on_portal_exited(portal_idx: int):
	var config: Dictionary = _portal_configs[portal_idx]
	var portal_key = str(config["key"])
	var sprite_node = _portal_sprites.get(portal_key)
	if sprite_node != null:
		sprite_node.stop()
		sprite_node.show_cel(0)
	_status_label.text = "Reader Rabbit 1 - Choose a Station"

func _on_portal_input(_viewport: Node, event: InputEvent, _shape_idx: int, portal_idx: int):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_activate_portal(portal_idx)
	elif event is InputEventScreenTouch and event.pressed:
		_activate_portal(portal_idx)

func _toggle_help():
	_help_panel.visible = not _help_panel.visible
	_quit_panel.visible = false
	_profile_panel.visible = false
	if _help_panel.visible:
		SpeechQueue.play_sequence(["POPUP:22000"])

func _show_quit_dialog():
	_quit_panel.visible = true
	_help_panel.visible = false
	_profile_panel.visible = false
	SpeechQueue.play_sequence(["POPUP:22001"])

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_toggle_help()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			if _help_panel.visible:
				_help_panel.visible = false
			elif _profile_panel.visible:
				_profile_panel.visible = false
			elif _quit_panel.visible:
				_quit_panel.visible = false
			else:
				_show_quit_dialog()
		elif _help_panel.visible or _quit_panel.visible or _profile_panel.visible:
			return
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
