extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const WORDS_PER_ROUND = 3

const TILE_X_POSITIONS = [139, 185, 231, 277, 323, 1, 47, 93, 369, 415, 461]
const SLOT_X_OFFSETS = [29, 61, 85]
const PAINT_CAN_IDS = [5028, 5029, 5030, 5031, 5032, 5033, 5034, 5035]
const RABBIT_WORK_IDS = [5005, 5006, 5007, 5008]
const BRUSH_IDS = [5009, 5010, 5011, 5012, 5013, 5014, 5015, 5016]
const SPLASH_IDS = [5017, 5018, 5019, 5020, 5021, 5022, 5023, 5024]
const MOUSE_IDS = [5026, 5036, 5037]

var _skill_level: int = 1
var _round_words: Array[String] = []
var _word_slots: Array[Array] = []
var _slot_buttons: Array[Array] = []
var _tile_letters: Array[String] = []
var _tile_used: Array[bool] = []
var _tile_nodes: Array[Node2D] = []
var _tile_sprites: Array[Node2D] = []
var _selected_tile_idx: int = -1
var _score: int = 0
var _rounds_done: int = 0
var _is_round_active: bool = true
var _picture_ids: Array = []

var _popup_overlay: CanvasLayer = null
var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _feedback_label: Label = null
var _monitors_layer: Node2D = null
var _tiles_layer: Node2D = null
var _cursor_sprite: Node2D = null
var _rabbit_sprite: Node2D = null
var _brush_sprite: Node2D = null
var _splash_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _dog_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("label")
	_rounds_done = GameData.get_completed_rounds("label")
	_picture_ids = GameData.get_picture_sprite_ids()
	_build_background()
	_build_stage_actors()
	_build_ui()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("label")
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round()
	SpeechQueue.play_sequence(["RR1_SND:908", "LABEL:5054"])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("LABEL256", 5000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_spawn_aseq(5001, Vector2(18, 224), true)
	_monitors_layer = Node2D.new()
	add_child(_monitors_layer)
	_tiles_layer = Node2D.new()
	add_child(_tiles_layer)

	_cursor_sprite = _spawn_aseq(5004, Vector2(29, 174), false)
	_cursor_sprite.visible = false
	var monitor_highlight = _spawn_aseq(5038, Vector2(24, 22), false)
	monitor_highlight.visible = false

	_rabbit_sprite = _spawn_aseq(5005, Vector2(14, 152), true)
	_brush_sprite = _spawn_aseq(5009, Vector2(120, 228), false)
	_brush_sprite.visible = false
	_splash_sprite = _spawn_aseq(5017, Vector2(120, 170), false)
	_splash_sprite.visible = false

	_mouse_sprite = _spawn_aseq(5036, Vector2(429, 42), true)
	_dog_sprite = _spawn_aseq(5027, Vector2(385, 220), true)

func _build_ui():
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 2)
	top_bar.size = Vector2(496, 20)
	top_bar.add_theme_constant_override("separation", 4)
	ui_layer.add_child(top_bar)

	_rule_label = Label.new()
	_rule_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rule_label.add_theme_font_size_override("font_size", 10)
	_rule_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_rule_label)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 10)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	_level_btn = Button.new()
	_level_btn.text = "Lvl " + str(_skill_level)
	_level_btn.add_theme_font_size_override("font_size", 9)
	_level_btn.pressed.connect(func(): _popup_overlay.open_levels())
	top_bar.add_child(_level_btn)

	var new_btn = Button.new()
	new_btn.text = "New"
	new_btn.add_theme_font_size_override("font_size", 9)
	new_btn.pressed.connect(_start_new_round)
	top_bar.add_child(new_btn)

	var menu_btn = Button.new()
	menu_btn.text = "Menu"
	menu_btn.add_theme_font_size_override("font_size", 9)
	menu_btn.pressed.connect(func(): _popup_overlay.open_menu())
	top_bar.add_child(menu_btn)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 9)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(56, 276)
	_feedback_label.size = Vector2(400, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("LABEL256", res_id):
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
	return sprite_node

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("label", _skill_level)
	_level_btn.text = "Lvl " + str(_skill_level)
	_start_new_round()

func _start_new_round():
	var level_titles = [
		"Labeler Lvl 1: Missing 1st Letter",
		"Labeler Lvl 2: Missing Last Letter",
		"Labeler Lvl 3: Missing Middle Vowel",
		"Labeler Lvl 4: Spell All 3 Words"
	]
	_rule_label.text = level_titles[_skill_level - 1]
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_selected_tile_idx = -1
	_is_round_active = true
	_cursor_sprite.visible = false
	_round_words = _pick_round_words()
	_build_word_panels()
	_build_letter_tiles()
	_feedback_label.text = "Pick a paint can or type A-Z to label each crate"

func _pick_round_words() -> Array[String]:
	var valid_words = GameData.filter_words_by_slot_masks(
		GameData.slot_masks[0] if GameData.slot_masks.size() > 0 else "",
		GameData.slot_masks[1] if GameData.slot_masks.size() > 1 else "",
		GameData.slot_masks[2] if GameData.slot_masks.size() > 2 else ""
	)
	if valid_words.size() < WORDS_PER_ROUND:
		return ["cat", "dog", "sun"]
	valid_words.shuffle()
	return valid_words.slice(0, WORDS_PER_ROUND)

func _build_word_panels():
	for child in _monitors_layer.get_children():
		child.queue_free()
	_word_slots.clear()
	_slot_buttons.clear()

	for word_idx in range(_round_words.size()):
		var target_word = _round_words[word_idx]
		var monitor_x = word_idx * 140 + 28
		var crate_node = _spawn_aseq(5002, Vector2(word_idx * 140 + 16, 166), false, _monitors_layer)
		crate_node.z_index = 1

		var pic_sprite = ASEQ_SPRITE_SCENE.instantiate()
		pic_sprite.position = Vector2(monitor_x, 26)
		if not _picture_ids.is_empty():
			var pic_id = int(_picture_ids[randi() % _picture_ids.size()])
			if pic_sprite.load_sheet("RR1_256", pic_id):
				pic_sprite.show_cel(0)
		_monitors_layer.add_child(pic_sprite)

		var hear_btn = Button.new()
		hear_btn.position = Vector2(monitor_x + 4, 114)
		hear_btn.size = Vector2(90, 20)
		hear_btn.text = "Hear Word"
		hear_btn.add_theme_font_size_override("font_size", 9)
		hear_btn.pressed.connect(func():
			var clip = GameData.get_word_audio_clip(target_word)
			if not clip.is_empty():
				SpeechQueue.play_sequence([clip])
		)
		_monitors_layer.add_child(hear_btn)

		var slot_chars: Array = []
		var word_btn_list: Array = []
		for char_idx in range(3):
			var is_blank = _is_slot_blank(char_idx)
			var slot_char = "_" if is_blank else target_word[char_idx]
			slot_chars.append(slot_char)

			var slot_btn = Button.new()
			slot_btn.position = Vector2(word_idx * 140 + SLOT_X_OFFSETS[char_idx], 174)
			slot_btn.size = Vector2(28, 38)
			slot_btn.text = slot_char.to_upper()
			slot_btn.disabled = not is_blank
			slot_btn.add_theme_font_size_override("font_size", 16)
			slot_btn.pressed.connect(_on_slot_pressed.bind(word_idx, char_idx))
			slot_btn.mouse_entered.connect(func():
				if _word_slots[word_idx][char_idx] == "_":
					_cursor_sprite.position = Vector2(word_idx * 140 + SLOT_X_OFFSETS[char_idx] - 3, 173)
					_cursor_sprite.visible = true
			)
			_monitors_layer.add_child(slot_btn)
			word_btn_list.append(slot_btn)
		_word_slots.append(slot_chars)
		_slot_buttons.append(word_btn_list)

func _is_slot_blank(char_idx: int) -> bool:
	match _skill_level:
		1:
			return char_idx == 0
		2:
			return char_idx == 2
		3:
			return char_idx == 1
		4:
			return true
	return char_idx == 0

func _build_letter_tiles():
	for child in _tiles_layer.get_children():
		child.queue_free()
	_tile_letters.clear()
	_tile_used.clear()
	_tile_nodes.clear()
	_tile_sprites.clear()

	for word_idx in range(_round_words.size()):
		var target_word = _round_words[word_idx]
		for char_idx in range(3):
			if _is_slot_blank(char_idx):
				_tile_letters.append(target_word[char_idx])

	var alphabet = "bcdfghjlmnprstvwaeiou"
	while _tile_letters.size() < 5:
		_tile_letters.append(alphabet[randi() % alphabet.length()])
	if _tile_letters.size() < TILE_X_POSITIONS.size():
		for ii in range(2):
			_tile_letters.append(alphabet[randi() % alphabet.length()])
	_tile_letters.shuffle()

	var tile_count = mini(_tile_letters.size(), TILE_X_POSITIONS.size())
	_tile_letters = _tile_letters.slice(0, tile_count)

	for tile_idx in range(tile_count):
		_tile_used.append(false)
		var tile_pos = Vector2(TILE_X_POSITIONS[tile_idx], 322)
		var holder = Node2D.new()
		holder.position = tile_pos
		_tiles_layer.add_child(holder)

		var can_id = PAINT_CAN_IDS[tile_idx % PAINT_CAN_IDS.size()]
		var can_sprite = _spawn_aseq(can_id, Vector2.ZERO, false, holder)

		var letter_lbl = Label.new()
		letter_lbl.position = Vector2(4, 16)
		letter_lbl.size = Vector2(36, 28)
		letter_lbl.text = _tile_letters[tile_idx].to_upper()
		letter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter_lbl.add_theme_font_size_override("font_size", 18)
		letter_lbl.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12, 1.0))
		holder.add_child(letter_lbl)

		var area = Area2D.new()
		area.position = Vector2(22, 26)
		area.input_pickable = true
		holder.add_child(area)
		var shape = RectangleShape2D.new()
		shape.size = Vector2(44, 52)
		var col = CollisionShape2D.new()
		col.shape = shape
		area.add_child(col)
		area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_on_tile_pressed(tile_idx)
			elif event is InputEventScreenTouch and event.pressed:
				_on_tile_pressed(tile_idx)
		)

		_tile_nodes.append(holder)
		_tile_sprites.append(can_sprite)

func _on_tile_pressed(tile_idx: int):
	if not _is_round_active or _tile_used[tile_idx]:
		return
	if _selected_tile_idx == tile_idx:
		_selected_tile_idx = -1
		_refresh_tile_styles()
		return
	_selected_tile_idx = tile_idx
	_refresh_tile_styles()
	var letter_char = _tile_letters[tile_idx]
	_feedback_label.text = "Click a blank '_' slot for '%s'" % letter_char.to_upper()
	var cues: Array = ["LABEL:5063"]
	var phonics = GameData.get_letter_phonics_clip(letter_char)
	if not phonics.is_empty():
		cues.append(phonics)
	SpeechQueue.play_sequence(cues)

func _refresh_tile_styles():
	for tile_idx in range(_tile_nodes.size()):
		var node = _tile_nodes[tile_idx]
		node.visible = not _tile_used[tile_idx]
		if tile_idx == _selected_tile_idx and not _tile_used[tile_idx]:
			node.modulate = Color(1.0, 0.95, 0.5, 1.0)
			node.position.y = 312.0
		else:
			node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			node.position.y = 322.0

func _on_slot_pressed(word_idx: int, char_idx: int):
	if not _is_round_active:
		return
	if _word_slots[word_idx][char_idx] != "_":
		return
	if _selected_tile_idx < 0 or _selected_tile_idx >= _tile_letters.size():
		_feedback_label.text = "Select a paint can below first"
		return
	_try_place_letter(word_idx, char_idx, _selected_tile_idx)

func _try_place_letter(word_idx: int, char_idx: int, tile_idx: int):
	var chosen_letter = _tile_letters[tile_idx].to_lower()
	var expected_letter = _round_words[word_idx][char_idx].to_lower()
	if chosen_letter == expected_letter:
		_word_slots[word_idx][char_idx] = chosen_letter
		_tile_used[tile_idx] = true
		_selected_tile_idx = -1
		var slot_btn: Button = _slot_buttons[word_idx][char_idx]
		slot_btn.text = chosen_letter.to_upper()
		slot_btn.disabled = true
		_cursor_sprite.visible = false
		_refresh_tile_styles()
		_score += 10 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]

		var color_idx = tile_idx % 4
		var variant_idx = tile_idx % BRUSH_IDS.size()
		_rabbit_sprite.load_sheet("LABEL256", RABBIT_WORK_IDS[color_idx])
		_rabbit_sprite.play_track(0, false)
		_brush_sprite.load_sheet("LABEL256", BRUSH_IDS[variant_idx])
		_brush_sprite.position = Vector2(word_idx * 140 + 40, 214)
		_brush_sprite.visible = true
		_brush_sprite.play_track(0, false)
		_splash_sprite.load_sheet("LABEL256", SPLASH_IDS[variant_idx])
		_splash_sprite.position = Vector2(word_idx * 140 + 50, 168)
		_splash_sprite.visible = true
		_splash_sprite.play_track(0, false)
		_mouse_sprite.load_sheet("LABEL256", MOUSE_IDS[tile_idx % MOUSE_IDS.size()])
		_mouse_sprite.play_track(0, false)

		if _is_word_complete(word_idx):
			var clip = GameData.get_word_audio_clip(_round_words[word_idx])
			_feedback_label.text = "Built %s!" % _round_words[word_idx].to_upper()
			var cues: Array = ["LABEL:5064"]
			if not clip.is_empty():
				cues.append(clip)
			SpeechQueue.play_sequence(cues)
		else:
			_feedback_label.text = "Good! Painted '%s'" % chosen_letter.to_upper()
			SpeechQueue.play_sequence(["LABEL:5000"])
		if _are_all_words_complete():
			_complete_round()
	else:
		_feedback_label.text = "'%s' does not go there" % chosen_letter.to_upper()
		_popup_overlay.play_wrong_answer_cue()

func _is_word_complete(word_idx: int) -> bool:
	for char_idx in range(3):
		if _word_slots[word_idx][char_idx] == "_":
			return false
	return true

func _are_all_words_complete() -> bool:
	for word_idx in range(_round_words.size()):
		if not _is_word_complete(word_idx):
			return false
	return true

func _complete_round():
	_is_round_active = false
	_rounds_done += 1
	GameData.record_round_completed("label", 60 * _skill_level)
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_feedback_label.text = "Factory complete! Starting next batch..."
	_rabbit_sprite.load_sheet("LABEL256", 5025)
	_rabbit_sprite.play_track(0, false)
	SpeechQueue.play_sequence(["LABEL:5064", "LABEL:5001"])
	await get_tree().create_timer(1.5).timeout
	if is_inside_tree():
		_start_new_round()

func _place_typed_letter(letter: String):
	if not _is_round_active:
		return
	var lower_letter = letter.to_lower()
	var matching_tile = -1
	for tile_idx in range(_tile_letters.size()):
		if not _tile_used[tile_idx] and _tile_letters[tile_idx].to_lower() == lower_letter:
			matching_tile = tile_idx
			break
	if matching_tile < 0:
		_feedback_label.text = "No '%s' paint can available" % letter.to_upper()
		_popup_overlay.play_wrong_answer_cue()
		return
	for word_idx in range(_round_words.size()):
		for char_idx in range(3):
			if _word_slots[word_idx][char_idx] == "_" and _round_words[word_idx][char_idx].to_lower() == lower_letter:
				_try_place_letter(word_idx, char_idx, matching_tile)
				return
	_feedback_label.text = "'%s' does not match any open slot" % letter.to_upper()
	_popup_overlay.play_wrong_answer_cue()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode >= KEY_A and event.keycode <= KEY_Z:
			_place_typed_letter(String.chr(event.keycode))
