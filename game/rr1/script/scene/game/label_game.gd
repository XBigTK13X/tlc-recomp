extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const WORDS_PER_ROUND = 3

var _skill_level: int = 1
var _round_words: Array[String] = []
var _word_slots: Array[Array] = []
var _slot_buttons: Array[Array] = []
var _word_sprites: Array[Node2D] = []
var _tile_letters: Array[String] = []
var _tile_used: Array[bool] = []
var _tile_buttons: Array[Button] = []
var _selected_tile_idx: int = -1
var _score: int = 0
var _rounds_done: int = 0
var _is_round_active: bool = true
var _label_sprite_ids: Array = []

var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _feedback_label: Label = null
var _words_row: HBoxContainer = null
var _tiles_row: HBoxContainer = null

func _ready():
	_skill_level = GameData.get_skill_level("label")
	_rounds_done = GameData.get_completed_rounds("label")
	_label_sprite_ids = GameData.get_sprite_ids_for_source("LABEL256")
	_build_background()
	_build_ui()
	_start_new_round()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("LABEL256", 5000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_ui():
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 6)
	top_bar.size = Vector2(496, 24)
	top_bar.add_theme_constant_override("separation", 6)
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
	_level_btn.add_theme_font_size_override("font_size", 10)
	_level_btn.pressed.connect(_cycle_skill_level)
	top_bar.add_child(_level_btn)

	var new_btn = Button.new()
	new_btn.text = "New"
	new_btn.add_theme_font_size_override("font_size", 10)
	new_btn.pressed.connect(_start_new_round)
	top_bar.add_child(new_btn)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_words_row = HBoxContainer.new()
	_words_row.position = Vector2(18, 52)
	_words_row.size = Vector2(476, 198)
	_words_row.add_theme_constant_override("separation", 14)
	ui_layer.add_child(_words_row)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(56, 268)
	_feedback_label.size = Vector2(400, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

	_tiles_row = HBoxContainer.new()
	_tiles_row.position = Vector2(18, 304)
	_tiles_row.size = Vector2(476, 48)
	_tiles_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tiles_row.add_theme_constant_override("separation", 6)
	ui_layer.add_child(_tiles_row)

func _cycle_skill_level():
	_set_skill_level((_skill_level % 4) + 1)

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("label", _skill_level)
	_level_btn.text = "Lvl " + str(_skill_level)
	_start_new_round()

func _start_new_round():
	var level_titles = [
		"Factory Lvl 1: Missing 1st Letter",
		"Factory Lvl 2: Missing Last Letter",
		"Factory Lvl 3: Missing Middle Vowel",
		"Factory Lvl 4: Spell All 3 Words"
	]
	_rule_label.text = level_titles[_skill_level - 1]
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_selected_tile_idx = -1
	_is_round_active = true
	_round_words = _pick_round_words()
	_build_word_panels()
	_build_letter_tiles()
	_feedback_label.text = "Pick a letter tile or type A-Z to fill the blanks"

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
	for child in _words_row.get_children():
		child.queue_free()
	_word_slots.clear()
	_slot_buttons.clear()
	_word_sprites.clear()

	for word_idx in range(_round_words.size()):
		var target_word = _round_words[word_idx]
		var card_panel = PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_words_row.add_child(card_panel)

		var card_box = VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 6)
		card_panel.add_child(card_box)

		var sprite_holder = Control.new()
		sprite_holder.custom_minimum_size = Vector2(120, 108)
		card_box.add_child(sprite_holder)

		var obj_sprite = ASEQ_SPRITE_SCENE.instantiate()
		obj_sprite.position = Vector2(20, 4)
		if not _label_sprite_ids.is_empty():
			var sprite_id = int(_label_sprite_ids[randi() % _label_sprite_ids.size()])
			if obj_sprite.load_sheet("LABEL256", sprite_id):
				obj_sprite.show_cel(0)
		sprite_holder.add_child(obj_sprite)
		_word_sprites.append(obj_sprite)

		var hear_btn = Button.new()
		hear_btn.text = "Hear: " + target_word.to_upper()
		hear_btn.add_theme_font_size_override("font_size", 10)
		hear_btn.pressed.connect(func():
			var clip = GameData.get_word_audio_clip(target_word)
			if not clip.is_empty():
				SpeechQueue.play_sequence([clip])
		)
		card_box.add_child(hear_btn)

		var slots_row = HBoxContainer.new()
		slots_row.add_theme_constant_override("separation", 4)
		card_box.add_child(slots_row)

		var slot_chars: Array = []
		var word_btn_list: Array = []
		for char_idx in range(3):
			var is_blank = _is_slot_blank(char_idx)
			var slot_char = "_" if is_blank else target_word[char_idx]
			slot_chars.append(slot_char)

			var slot_btn = Button.new()
			slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot_btn.custom_minimum_size = Vector2(36, 42)
			slot_btn.text = slot_char.to_upper()
			slot_btn.disabled = not is_blank
			slot_btn.add_theme_font_size_override("font_size", 18)
			slot_btn.pressed.connect(_on_slot_pressed.bind(word_idx, char_idx))
			slots_row.add_child(slot_btn)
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
	for child in _tiles_row.get_children():
		child.queue_free()
	_tile_letters.clear()
	_tile_used.clear()
	_tile_buttons.clear()

	for word_idx in range(_round_words.size()):
		var target_word = _round_words[word_idx]
		for char_idx in range(3):
			if _is_slot_blank(char_idx):
				_tile_letters.append(target_word[char_idx])

	var alphabet = "bcdfghjlmnprstvwaeiou"
	for extra_idx in range(2):
		var rand_char = alphabet[randi() % alphabet.length()]
		_tile_letters.append(rand_char)
	_tile_letters.shuffle()

	for tile_idx in range(_tile_letters.size()):
		_tile_used.append(false)
		var tile_btn = Button.new()
		tile_btn.custom_minimum_size = Vector2(34, 42)
		tile_btn.text = _tile_letters[tile_idx].to_upper()
		tile_btn.add_theme_font_size_override("font_size", 16)
		tile_btn.pressed.connect(_on_tile_pressed.bind(tile_idx))
		_tiles_row.add_child(tile_btn)
		_tile_buttons.append(tile_btn)

func _on_tile_pressed(tile_idx: int):
	if not _is_round_active or _tile_used[tile_idx]:
		return
	if _selected_tile_idx == tile_idx:
		_selected_tile_idx = -1
		_refresh_tile_styles()
		return
	_selected_tile_idx = tile_idx
	_refresh_tile_styles()
	_feedback_label.text = "Click a blank '_' slot for '%s'" % _tile_letters[tile_idx].to_upper()

func _refresh_tile_styles():
	for tile_idx in range(_tile_buttons.size()):
		var btn = _tile_buttons[tile_idx]
		btn.disabled = _tile_used[tile_idx]
		if tile_idx == _selected_tile_idx and not _tile_used[tile_idx]:
			btn.modulate = Color(1.0, 0.92, 0.45, 1.0)
		else:
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _on_slot_pressed(word_idx: int, char_idx: int):
	if not _is_round_active:
		return
	if _word_slots[word_idx][char_idx] != "_":
		return
	if _selected_tile_idx < 0 or _selected_tile_idx >= _tile_letters.size():
		_feedback_label.text = "Select a letter tile below first"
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
		_refresh_tile_styles()
		_score += 10 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
		if _is_word_complete(word_idx):
			var clip = GameData.get_word_audio_clip(_round_words[word_idx])
			_feedback_label.text = "Built %s!" % _round_words[word_idx].to_upper()
			var cues: Array = ["LABEL:5000"]
			if not clip.is_empty():
				cues.append(clip)
			SpeechQueue.play_sequence(cues)
		else:
			_feedback_label.text = "Good! Placed '%s'" % chosen_letter.to_upper()
			SpeechQueue.play_sequence(["LABEL:5000"])
		if _are_all_words_complete():
			_complete_round()
	else:
		_feedback_label.text = "'%s' does not go there" % chosen_letter.to_upper()
		SpeechQueue.play_sequence(["POPUP:22001"])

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
		_feedback_label.text = "No '%s' tile available" % letter.to_upper()
		SpeechQueue.play_sequence(["POPUP:22001"])
		return
	for word_idx in range(_round_words.size()):
		for char_idx in range(3):
			if _word_slots[word_idx][char_idx] == "_" and _round_words[word_idx][char_idx].to_lower() == lower_letter:
				_try_place_letter(word_idx, char_idx, matching_tile)
				return
	_feedback_label.text = "'%s' does not match any open slot" % letter.to_upper()
	SpeechQueue.play_sequence(["POPUP:22001"])

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode >= KEY_A and event.keycode <= KEY_Z:
			_place_typed_letter(String.chr(event.keycode))
