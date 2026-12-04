extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const KEY_ROWS = [
	"ABCDEFGHI",
	"JKLMNOPQR",
	"STUVWXYZ "
]

var _typed_name: String = ""
var _roster_labels: Array = []
var _roster_highlight: ColorRect = null
var _scroll_offset: int = 0
var _selected_profile_idx: int = 0
var _popup_overlay: CanvasLayer = null
var _play_btn_sprite: Node2D = null

func _ready():
	var existing_names = GameData.get_profile_names()
	_typed_name = "" if existing_names.is_empty() else GameData.get_active_profile_name()
	_build_background()
	_build_roster_display()
	_build_keyboard_grid()
	_build_action_buttons()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_popup_overlay.set_screen_palette(800)
	_refresh_roster()
	SpeechQueue.play_sequence(["RR1_SND:801", "RR1_SND:800"], 5)

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 800)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_roster_display():
	_roster_highlight = ColorRect.new()
	_roster_highlight.position = Vector2(28, 30)
	_roster_highlight.size = Vector2(400, 24)
	_roster_highlight.color = Color(0.55, 0.65, 0.85, 0.45)
	_roster_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_highlight.visible = false
	add_child(_roster_highlight)

	for ii in range(3):
		var row_label = NFNT_LABEL_SCRIPT.new()
		row_label.position = Vector2(34, 28 + ii * 25)
		add_child(row_label)
		row_label.setup("RR1_SND", 502, "", Color(0.0, 0.0, 0.0, 1.0))
		_roster_labels.append(row_label)
		_add_hit_zone(Vector2(28, 30 + ii * 25), Vector2(400, 24), func(): _on_roster_row_clicked(ii))

	_add_hit_zone(Vector2(436, 36), Vector2(44, 34), func(): _scroll_roster(-1))
	_add_hit_zone(Vector2(436, 72), Vector2(44, 34), func(): _scroll_roster(1))

func _on_roster_row_clicked(row_idx: int):
	var names = GameData.get_profile_names()
	var list_idx = _scroll_offset + row_idx
	if list_idx >= 0 and list_idx < names.size():
		_selected_profile_idx = list_idx
		_typed_name = names[list_idx]
		_refresh_roster()

func _build_keyboard_grid():
	for row_idx in range(KEY_ROWS.size()):
		var row_str = str(KEY_ROWS[row_idx])
		for col_idx in range(row_str.length()):
			var key_char = row_str[col_idx]
			var key_pos = Vector2(14 + col_idx * 54, 125 + row_idx * 53)
			var key_sprite = _spawn_aseq(800, key_pos)

			if key_char != " ":
				var key_label = NFNT_LABEL_SCRIPT.new()
				key_label.position = key_pos + Vector2(26, 3)
				add_child(key_label)
				key_label.setup("RR1_SND", 500, key_char, Color(0.0, 0.0, 0.0, 1.0), true)

			_add_sprite_hit(key_sprite, key_pos, Vector2(52, 52), func(): _on_key_pressed(key_char))

func _build_action_buttons():
	var actions = [
		{"res_id": 801, "pos": Vector2(14, 289), "handler": _delete_letter},
		{"res_id": 802, "pos": Vector2(136, 289), "handler": _delete_name},
		{"res_id": 803, "pos": Vector2(258, 289), "handler": _play_game},
		{"res_id": 804, "pos": Vector2(380, 289), "handler": _on_exit_pressed}
	]
	for item in actions:
		var btn_sprite = _spawn_aseq(int(item["res_id"]), item["pos"])
		if int(item["res_id"]) == 803:
			_play_btn_sprite = btn_sprite
		_add_sprite_hit(btn_sprite, item["pos"], Vector2(117, 84), item["handler"])

func _on_key_pressed(key_char: String):
	if key_char == " " and _typed_name.is_empty():
		return
	var names = GameData.get_profile_names()
	var is_new_candidate = not names.has(_typed_name)
	if names.size() >= 99 and is_new_candidate and _typed_name.is_empty():
		_popup_overlay.open_sign_in_notice(true)
		return
	if _typed_name.length() < 16:
		var formatted_char = key_char
		if key_char != " ":
			var should_upper = _typed_name.is_empty() or _typed_name[_typed_name.length() - 1] == " "
			formatted_char = key_char.to_upper() if should_upper else key_char.to_lower()
		_typed_name += formatted_char
		_match_roster_prefix()
	_refresh_roster()
	SpeechQueue.stop_audio()
	if key_char == " ":
		SpeechQueue.play_speech("RR1_SND:802", 5)
	else:
		var clip = GameData.get_letter_phonics_clip(key_char)
		if not clip.is_empty():
			SpeechQueue.play_speech(clip, 5)

func _match_roster_prefix():
	if _typed_name.is_empty():
		return
	var names = GameData.get_profile_names()
	var lower_typed = _typed_name.to_lower()
	for ii in range(names.size()):
		if names[ii].to_lower().begins_with(lower_typed):
			_selected_profile_idx = ii
			_scroll_offset = maxi(0, ii - 2)
			return

func _delete_letter():
	SpeechQueue.stop_audio()
	if _typed_name.length() > 0:
		_typed_name = _typed_name.substr(0, _typed_name.length() - 1)
		_match_roster_prefix()
		_refresh_roster()

func _delete_name():
	var target_name = _typed_name.strip_edges()
	if target_name.is_empty() or not GameData.get_profile_names().has(target_name):
		return
	_popup_overlay.open_delete_confirm(func():
		if GameData.delete_profile(target_name):
			_typed_name = GameData.get_active_profile_name()
			_scroll_offset = 0
			_selected_profile_idx = 0
			_refresh_roster()
	)

func _play_game():
	var clean_name = _typed_name.strip_edges()
	if clean_name.is_empty():
		return
	var names = GameData.get_profile_names()
	if names.size() >= 99 and not names.has(clean_name):
		_popup_overlay.open_sign_in_notice(true)
		return
	GameData.set_active_profile(clean_name)
	Scenes.goto(Scenes.STATION_HUB)

func _on_exit_pressed():
	_popup_overlay.open_menu()

func _scroll_roster(delta: int):
	var names = GameData.get_profile_names()
	if names.is_empty():
		return
	_selected_profile_idx = clampi(_selected_profile_idx + delta, 0, names.size() - 1)
	_typed_name = names[_selected_profile_idx]
	_scroll_offset = maxi(0, _selected_profile_idx - 2)
	_refresh_roster()

func _refresh_roster():
	var names = GameData.get_profile_names()
	var display_entries: Array[String] = []
	var active_row: int = -1
	if names.is_empty():
		if not _typed_name.is_empty():
			display_entries.append(_typed_name)
			active_row = 0
	else:
		var match_idx = -1
		for ii in range(names.size()):
			if names[ii].to_lower() == _typed_name.to_lower():
				match_idx = ii
				break
		if match_idx >= 0:
			_selected_profile_idx = match_idx
			if match_idx < _scroll_offset:
				_scroll_offset = match_idx
			elif match_idx >= _scroll_offset + 3:
				_scroll_offset = match_idx - 2
			for ii in range(3):
				var list_idx = _scroll_offset + ii
				if list_idx < names.size():
					display_entries.append(names[list_idx])
			active_row = match_idx - _scroll_offset
		else:
			if not _typed_name.is_empty():
				display_entries.append(_typed_name)
				active_row = 0
				for ii in range(2):
					var list_idx = _scroll_offset + ii
					if list_idx < names.size():
						display_entries.append(names[list_idx])
			else:
				for ii in range(3):
					var list_idx = _scroll_offset + ii
					if list_idx < names.size():
						display_entries.append(names[list_idx])

	if _roster_highlight != null:
		if active_row >= 0 and active_row < 3:
			_roster_highlight.position = Vector2(28, 30 + active_row * 25)
			_roster_highlight.visible = true
		else:
			_roster_highlight.visible = false

	for ii in range(_roster_labels.size()):
		if ii < display_entries.size():
			var is_active = ii == active_row
			_roster_labels[ii].set_color(Color(0.0, 0.0, 0.65, 1.0) if is_active else Color(0.0, 0.0, 0.0, 1.0))
			_roster_labels[ii].set_text(display_entries[ii])
		else:
			_roster_labels[ii].set_text("")

	if _play_btn_sprite != null:
		var has_input = not _typed_name.strip_edges().is_empty()
		if not has_input and _play_btn_sprite.get_track_count() > 1:
			_play_btn_sprite.play_track(1, false)
		elif has_input:
			_play_btn_sprite.play_track(0, false)

func _spawn_aseq(res_id: int, pos: Vector2) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	add_child(sprite_node)
	if sprite_node.load_sheet("RR1_256", res_id):
		sprite_node.set_palette(800)
		sprite_node.play_track(0, false)
	return sprite_node

func _add_sprite_hit(sprite_node: Node2D, pos: Vector2, hit_size: Vector2, handler: Callable):
	_add_hit_zone(pos, hit_size, func():
		var is_disabled_play = sprite_node == _play_btn_sprite and _typed_name.strip_edges().is_empty()
		if not is_disabled_play:
			sprite_node.resume()
		handler.call()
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
			_popup_overlay.open_menu()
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
