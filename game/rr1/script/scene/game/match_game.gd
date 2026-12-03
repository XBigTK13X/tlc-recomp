extends Node2D

enum MatchMode {
	PICTURE_TO_PICTURE,
	PICTURE_TO_WORD,
	RHYMING_PAIRS
}

var _mode: int = MatchMode.PICTURE_TO_WORD
var _cards: Array[Dictionary] = []
var _card_buttons: Array[Button] = []
var _selected_indices: Array[int] = []
var _matched_count: int = 0
var _score: int = 0
var _is_locked: bool = false

var _mode_button: Button = null
var _score_label: Label = null
var _status_label: Label = null
var _grid: GridContainer = null

func _ready():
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
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_score_label = Label.new()
	_score_label.text = "Score: 0"
	_score_label.add_theme_font_size_override("font_size", 11)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	_mode_button = Button.new()
	_mode_button.text = "Mode: Pic-Word"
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

func _cycle_mode():
	_mode = (_mode + 1) % 3
	var mode_names = ["Pic-Pic", "Pic-Word", "Rhymes"]
	_mode_button.text = "Mode: " + mode_names[_mode]
	_start_new_round()

func _start_new_round():
	_selected_indices.clear()
	_matched_count = 0
	_is_locked = false
	_cards = _generate_card_pairs()
	_rebuild_grid()
	_status_label.text = "Find all 6 matching pairs"

func _generate_card_pairs() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	if _mode == MatchMode.RHYMING_PAIRS:
		var rhyme_groups = _find_rhyme_pairs(6)
		for pair_idx in range(rhyme_groups.size()):
			var pair_words: Array = rhyme_groups[pair_idx]
			deck.append({"pair_id": pair_idx, "label": str(pair_words[0]).to_upper(), "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": str(pair_words[1]).to_upper(), "revealed": false, "matched": false})
	else:
		var chosen_words = _pick_unique_words(6)
		for pair_idx in range(chosen_words.size()):
			var word_text = chosen_words[pair_idx].to_upper()
			var first_label = "[" + word_text + "]" if _mode == MatchMode.PICTURE_TO_PICTURE else "IMG:" + word_text
			var second_label = "[" + word_text + "]" if _mode == MatchMode.PICTURE_TO_PICTURE else word_text
			deck.append({"pair_id": pair_idx, "label": first_label, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": second_label, "revealed": false, "matched": false})
	deck.shuffle()
	return deck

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
	for card_index in range(_cards.size()):
		var button = Button.new()
		button.custom_minimum_size = Vector2(86, 86)
		button.text = "?"
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_card_pressed.bind(card_index))
		_grid.add_child(button)
		_card_buttons.append(button)

func _on_card_pressed(card_index: int):
	if _is_locked:
		return
	var card = _cards[card_index]
	if bool(card["matched"]) or bool(card["revealed"]):
		return
	card["revealed"] = true
	_animate_card_flip(_card_buttons[card_index], str(card["label"]))
	_selected_indices.append(card_index)
	if _selected_indices.size() == 2:
		_evaluate_pair()

func _animate_card_flip(button: Button, face_text: String):
	button.text = face_text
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
		_score += 15
		_score_label.text = "Score: " + str(_score)
		_status_label.text = "Matched! Pairs: %d/6" % _matched_count
		SpeechQueue.play_sequence(["MATCH:2000"])
		_selected_indices.clear()
		_is_locked = false
		if _matched_count * 2 >= _cards.size():
			_status_label.text = "All pairs matched! Score: " + str(_score)
	else:
		_status_label.text = "Not a match, try again"
		SpeechQueue.play_sequence(["POPUP:22001"])
		await get_tree().create_timer(0.65).timeout
		first_card["revealed"] = false
		second_card["revealed"] = false
		_card_buttons[first_idx].text = "?"
		_card_buttons[second_idx].text = "?"
		_selected_indices.clear()
		_is_locked = false

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
