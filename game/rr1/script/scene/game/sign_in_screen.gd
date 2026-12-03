extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

const KEY_ROWS = [
	"ABCDEFGHI",
	"JKLMNOPQR",
	"STUVWXYZ "
]

var _typed_name: String = ""
var _roster_labels: Array[Label] = []
var _name_entry_label: Label = null
var _scroll_offset: int = 0
var _selected_profile_idx: int = 0
var _popup_overlay: CanvasLayer = null

func _ready():
	_typed_name = "" if GameData.is_first_run() else GameData.get_active_profile_name()
	_build_background()
	_build_roster_display()
	_build_keyboard_grid()
	_build_action_buttons()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_refresh_roster()
	if GameData.is_first_run():
		SpeechQueue.play_sequence(["RR1_SND:800", "POPUP:22046"])
	else:
		SpeechQueue.play_sequence(["RR1_SND:800"])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 800)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_roster_display():
	_name_entry_label = Label.new()
	_name_entry_label.position = Vector2(30, 36)
	_name_entry_label.size = Vector2(396, 24)
	_name_entry_label.add_theme_font_size_override("font_size", 14)
	_name_entry_label.add_theme_color_override("font_color", Color(0.1, 0.12, 0.35, 1.0))
	add_child(_name_entry_label)

	for ii in range(3):
		var row_label = Label.new()
		row_label.position = Vector2(30, 62 + ii * 15)
		row_label.size = Vector2(396, 16)
		row_label.add_theme_font_size_override("font_size", 10)
		row_label.add_theme_color_override("font_color", Color(0.18, 0.2, 0.25, 1.0))
		add_child(row_label)
		_roster_labels.append(row_label)

	_add_hit_zone(Vector2(436, 36), Vector2(44, 34), func(): _scroll_roster(-1))
	_add_hit_zone(Vector2(436, 72), Vector2(44, 34), func(): _scroll_roster(1))

func _build_keyboard_grid():
	for row_idx in range(KEY_ROWS.size()):
		var row_str = str(KEY_ROWS[row_idx])
		for col_idx in range(row_str.length()):
			var key_char = row_str[col_idx]
			var key_pos = Vector2(16 + col_idx * 53, 126 + row_idx * 53)
			var key_sprite = _spawn_aseq(800, key_pos)

			var key_label = Label.new()
			key_label.position = key_pos + Vector2(2, 10)
			key_label.size = Vector2(48, 32)
			key_label.text = "SPC" if key_char == " " else key_char
			key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			key_label.add_theme_font_size_override("font_size", 13 if key_char == " " else 20)
			key_label.add_theme_color_override("font_color", Color(0.12, 0.12, 0.18, 1.0))
			key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(key_label)

			_add_sprite_hit(key_sprite, key_pos, Vector2(52, 52), func(): _on_key_pressed(key_char))

func _build_action_buttons():
	var actions = [
		{"res_id": 801, "pos": Vector2(16, 290), "handler": _delete_letter},
		{"res_id": 802, "pos": Vector2(137, 290), "handler": _delete_name},
		{"res_id": 803, "pos": Vector2(258, 290), "handler": _play_game},
		{"res_id": 804, "pos": Vector2(379, 290), "handler": _on_exit_pressed}
	]
	for item in actions:
		var btn_sprite = _spawn_aseq(int(item["res_id"]), item["pos"])
		_add_sprite_hit(btn_sprite, item["pos"], Vector2(117, 84), item["handler"])

func _on_key_pressed(key_char: String):
	if _typed_name.length() < 16:
		_typed_name += key_char
	_refresh_roster()
	if key_char == " ":
		SpeechQueue.play_sequence(["RR1_SND:802"])
	else:
		var clip = GameData.get_letter_phonics_clip(key_char)
		if not clip.is_empty():
			SpeechQueue.play_sequence([clip])

func _delete_letter():
	if _typed_name.length() > 0:
		_typed_name = _typed_name.substr(0, _typed_name.length() - 1)
		_refresh_roster()
	SpeechQueue.play_sequence(["RR1_SND:801"])

func _delete_name():
	var target_name = _typed_name.strip_edges()
	if GameData.delete_profile(target_name):
		_typed_name = GameData.get_active_profile_name()
		_refresh_roster()
	else:
		_popup_overlay.open_sign_in_notice(false)

func _play_game():
	var clean_name = _typed_name.strip_edges()
	if clean_name.is_empty():
		SpeechQueue.play_sequence(["POPUP:22001"])
		return
	GameData.set_active_profile(clean_name)
	Scenes.goto(Scenes.STATION_HUB)

func _on_exit_pressed():
	_popup_overlay.open_quit()

func _scroll_roster(delta: int):
	var names = GameData.get_profile_names()
	if names.is_empty():
		return
	_selected_profile_idx = clampi(_selected_profile_idx + delta, 0, names.size() - 1)
	_typed_name = names[_selected_profile_idx]
	_scroll_offset = maxi(0, _selected_profile_idx - 2)
	_refresh_roster()

func _refresh_roster():
	_name_entry_label.text = "Player: " + _typed_name + "_"
	var names = GameData.get_profile_names()
	for ii in range(_roster_labels.size()):
		var list_idx = _scroll_offset + ii
		if list_idx < names.size():
			var prefix = "> " if names[list_idx] == _typed_name else "  "
			_roster_labels[ii].text = prefix + names[list_idx]
		else:
			_roster_labels[ii].text = ""

func _spawn_aseq(res_id: int, pos: Vector2) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("RR1_256", res_id):
		sprite_node.show_cel(0)
	add_child(sprite_node)
	return sprite_node

func _add_sprite_hit(sprite_node: Node2D, pos: Vector2, hit_size: Vector2, handler: Callable):
	var area = _add_hit_zone(pos, hit_size, handler)
	area.mouse_entered.connect(func():
		if sprite_node.get_cel_count() > 1:
			sprite_node.show_cel(1)
	)
	area.mouse_exited.connect(func():
		sprite_node.show_cel(0)
	)

func _add_hit_zone(pos: Vector2, hit_size: Vector2, handler: Callable) -> Area2D:
	var area = Area2D.new()
	area.position = pos + hit_size * 0.5
	area.input_pickable = true
	add_child(area)
	var shape = RectangleShape2D.new()
	shape.size = hit_size
	var collision = CollisionShape2D.new()
	collision.shape = shape
	area.add_child(collision)
	area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handler.call()
		elif event is InputEventScreenTouch and event.pressed:
			handler.call()
	)
	return area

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
		elif event.keycode == KEY_BACKSPACE:
			_delete_letter()
		elif event.keycode == KEY_SPACE:
			_on_key_pressed(" ")
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_play_game()
		elif event.keycode == KEY_UP:
			_scroll_roster(-1)
		elif event.keycode == KEY_DOWN:
			_scroll_roster(1)
		elif event.keycode >= KEY_A and event.keycode <= KEY_Z:
			var char_str = char(65 + (event.keycode - KEY_A))
			_on_key_pressed(char_str)

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_ENTER:
			_play_game()
		elif event.keycode == KEY_BACKSPACE:
			_delete_letter()
		elif event.keycode == KEY_SPACE:
			_on_key_pressed(" ")
		elif event.keycode >= KEY_A and event.keycode <= KEY_Z:
			_on_key_pressed(String.chr(event.keycode))
		elif event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_quit()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
