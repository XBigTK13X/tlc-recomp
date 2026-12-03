extends Node2D

enum MatchMode {
	PICTURE_TO_PICTURE = 1,
	PICTURE_TO_WORD = 2,
	WORD_TO_WORD = 3,
	RHYMING_PAIRS = 4
}

var _skill_level: int = 2
var _cards: Array[Dictionary] = []
var _card_buttons: Array[Button] = []
var _card_icons: Array[TextureRect] = []
var _selected_indices: Array[int] = []
var _matched_count: int = 0
var _score: int = 0
var _rounds_done: int = 0
var _is_locked: bool = false
var _picture_ids: Array = []

var _mode_button: Button = null
var _score_label: Label = null
var _status_label: Label = null
var _grid: GridContainer = null

func _ready():
	_skill_level = GameData.get_skill_level("match")
	_rounds_done = GameData.get_completed_rounds("match")
	_picture_ids = GameData.get_picture_sprite_ids()
	_build_background()
	_build_ui()
	_start_new_round()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("MATCH256", 2000)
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

	_status_label = Label.new()
	_status_label.text = "Match Game"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 10)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	_mode_button = Button.new()
	_mode_button.add_theme_font_size_override("font_size", 10)
	_mode_button.pressed.connect(_cycle_mode)
	top_bar.add_child(_mode_button)

	var reset_btn = Button.new()
	reset_btn.text = "New"
	reset_btn.add_theme_font_size_override("font_size", 10)
	reset_btn.pressed.connect(_start_new_round)
	top_bar.add_child(reset_btn)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.position = Vector2(66, 56)
	_grid.size = Vector2(380, 290)
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	ui_layer.add_child(_grid)

	_update_mode_button_text()

func _update_mode_button_text():
	var mode_names = ["", "Lvl 1: Pic-Pic", "Lvl 2: Pic-Word", "Lvl 3: Word-Word", "Lvl 4: Rhymes"]
	_mode_button.text = mode_names[_skill_level]

func _cycle_mode():
	_set_skill_level((_skill_level % 4) + 1)

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("match", _skill_level)
	_update_mode_button_text()
	_start_new_round()

func _start_new_round():
	_selected_indices.clear()
	_matched_count = 0
	_is_locked = false
	_cards = _generate_card_pairs()
	_rebuild_grid()
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_status_label.text = "Find all 6 matching pairs"

func _get_picture_texture(pic_id: int) -> Texture2D:
	var cels = GameData.get_sprite_cel_textures("RR1_256", pic_id)
	if not cels.is_empty():
		return cels[0]
	return null

func _generate_card_pairs() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	if _skill_level == MatchMode.RHYMING_PAIRS:
		var rhyme_groups = _find_rhyme_pairs(6)
		for pair_idx in range(rhyme_groups.size()):
			var pair_words: Array = rhyme_groups[pair_idx]
			var word_a = str(pair_words[0])
			var word_b = str(pair_words[1])
			deck.append({"pair_id": pair_idx, "label": word_a.to_upper(), "word": word_a, "pic_id": 0, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": word_b.to_upper(), "word": word_b, "pic_id": 0, "revealed": false, "matched": false})
	elif _skill_level == MatchMode.PICTURE_TO_PICTURE:
		var chosen_pics = _pick_unique_pictures(6)
		for pair_idx in range(chosen_pics.size()):
			var pic_id = int(chosen_pics[pair_idx])
			var audio_key = "RR1_SND:" + str(pic_id)
			deck.append({"pair_id": pair_idx, "label": "", "word": "", "audio_key": audio_key, "pic_id": pic_id, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": "", "word": "", "audio_key": audio_key, "pic_id": pic_id, "revealed": false, "matched": false})
	elif _skill_level == MatchMode.PICTURE_TO_WORD:
		var chosen_words = _pick_unique_words(6)
		var shuffled_pics = _pick_unique_pictures(6)
		for pair_idx in range(chosen_words.size()):
			var word_val = chosen_words[pair_idx]
			var pic_id = int(shuffled_pics[pair_idx]) if pair_idx < shuffled_pics.size() else 0
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": pic_id, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": 0, "revealed": false, "matched": false})
	else:
		var chosen_words = _pick_unique_words(6)
		for pair_idx in range(chosen_words.size()):
			var word_val = chosen_words[pair_idx]
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": 0, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": 0, "revealed": false, "matched": false})
	deck.shuffle()
	return deck

func _pick_unique_pictures(count: int) -> Array:
	if _picture_ids.is_empty():
		return []
	var pool = _picture_ids.duplicate()
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))

func _pick_unique_words(count: int) -> Array[String]:
	var pool = GameData.cvc_words.duplicate()
	if pool.is_empty():
		return ["cat", "bat", "dog", "sun", "hat", "pig"]
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))

func _find_rhyme_pairs(pair_count: int) -> Array:
	var by_ending: Dictionary = {}
	for word_value in GameData.cvc_words:
		if word_value.length() != 3:
			continue
		var ending = word_value.substr(1, 2)
		if not by_ending.has(ending):
			by_ending[ending] = []
		by_ending[ending].append(word_value)
	var pairs: Array = []
	var endings = by_ending.keys()
	endings.shuffle()
	for ending in endings:
		var group: Array = by_ending[ending]
		if group.size() >= 2:
			group.shuffle()
			pairs.append([group[0], group[1]])
			if pairs.size() >= pair_count:
				break
	return pairs

func _rebuild_grid():
	for child in _grid.get_children():
		child.queue_free()
	_card_buttons.clear()
	_card_icons.clear()
	for card_index in range(_cards.size()):
		var button = Button.new()
		button.custom_minimum_size = Vector2(86, 86)
		button.text = "?"
		button.add_theme_font_size_override("font_size", 15)
		button.pressed.connect(_on_card_pressed.bind(card_index))

		var icon_rect = TextureRect.new()
		icon_rect.visible = false
		icon_rect.position = Vector2(11, 8)
		icon_rect.size = Vector2(64, 56)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon_rect)

		_grid.add_child(button)
		_card_buttons.append(button)
		_card_icons.append(icon_rect)
	if not _card_buttons.is_empty():
		_card_buttons[0].grab_focus()

func _on_card_pressed(card_index: int):
	if _is_locked:
		return
	var card = _cards[card_index]
	if bool(card["matched"]) or bool(card["revealed"]):
		return
	card["revealed"] = true
	_animate_card_flip(card_index, card)
	var audio_clip = str(card.get("audio_key", ""))
	if audio_clip.is_empty():
		audio_clip = GameData.get_word_audio_clip(str(card.get("word", "")))
	if not audio_clip.is_empty():
		SpeechQueue.play_sequence([audio_clip])
	_selected_indices.append(card_index)
	if _selected_indices.size() == 2:
		_evaluate_pair()

func _animate_card_flip(card_index: int, card: Dictionary):
	var button = _card_buttons[card_index]
	var icon_rect = _card_icons[card_index]
	var pic_id = int(card.get("pic_id", 0))
	if pic_id > 0:
		var tex = _get_picture_texture(pic_id)
		if tex != null:
			icon_rect.texture = tex
			icon_rect.visible = true
			button.text = ""
		else:
			icon_rect.visible = false
			button.text = str(card.get("label", ""))
	else:
		icon_rect.visible = false
		button.text = str(card.get("label", ""))
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(0.1, 1.0), 0.08)
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.08)

func _evaluate_pair():
	_is_locked = true
	var first_idx = _selected_indices[0]
	var second_idx = _selected_indices[1]
	var first_card = _cards[first_idx]
	var second_card = _cards[second_idx]
	if int(first_card["pair_id"]) == int(second_card["pair_id"]):
		first_card["matched"] = true
		second_card["matched"] = true
		_card_buttons[first_idx].disabled = true
		_card_buttons[second_idx].disabled = true
		_matched_count += 1
		_score += 15 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
		_status_label.text = "Matched! Pairs: %d/6" % _matched_count
		SpeechQueue.play_sequence(["MATCH:2000"])
		_selected_indices.clear()
		_is_locked = false
		if _matched_count * 2 >= _cards.size():
			_complete_round()
	else:
		_status_label.text = "Not a match, try again"
		SpeechQueue.play_sequence(["POPUP:22001"])
		await get_tree().create_timer(0.7).timeout
		if not is_inside_tree():
			return
		first_card["revealed"] = false
		second_card["revealed"] = false
		_card_buttons[first_idx].text = "?"
		_card_buttons[second_idx].text = "?"
		_card_icons[first_idx].visible = false
		_card_icons[second_idx].visible = false
		_selected_indices.clear()
		_is_locked = false

func _complete_round():
	_is_locked = true
	_rounds_done += 1
	GameData.record_round_completed("match", 90 * _skill_level)
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_status_label.text = "All pairs matched! Starting next round..."
	SpeechQueue.play_sequence(["MATCH:2000"])
	await get_tree().create_timer(1.4).timeout
	if is_inside_tree():
		_start_new_round()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
