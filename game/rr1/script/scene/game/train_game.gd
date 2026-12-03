extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const CHAIN_LENGTH = 4

var _skill_level: int = 1
var _target_chain: Array[String] = []
var _player_chain: Array[String] = []
var _step_index: int = 1
var _candidate_words: Array[String] = []
var _score: int = 0
var _rounds_done: int = 0
var _is_round_active: bool = true

var _chain_label: Label = null
var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _feedback_label: Label = null
var _candidates_box: HBoxContainer = null
var _train_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("train")
	_rounds_done = GameData.get_completed_rounds("train")
	_build_background()
	_build_train_sprite()
	_build_ui()
	_start_new_train()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("TRAIN256", 3000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_train_sprite():
	_train_sprite = ASEQ_SPRITE_SCENE.instantiate()
	_train_sprite.position = Vector2(40, 110)
	if _train_sprite.load_sheet("TRAIN256", 3001):
		_train_sprite.play_track(0, true)
	add_child(_train_sprite)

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
	new_btn.pressed.connect(_start_new_train)
	top_bar.add_child(new_btn)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	var chain_panel = PanelContainer.new()
	chain_panel.position = Vector2(24, 198)
	chain_panel.size = Vector2(464, 48)
	ui_layer.add_child(chain_panel)

	_chain_label = Label.new()
	_chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chain_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chain_label.add_theme_font_size_override("font_size", 16)
	chain_panel.add_child(_chain_label)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(46, 256)
	_feedback_label.size = Vector2(420, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

	_candidates_box = HBoxContainer.new()
	_candidates_box.position = Vector2(56, 294)
	_candidates_box.size = Vector2(400, 48)
	_candidates_box.add_theme_constant_override("separation", 14)
	ui_layer.add_child(_candidates_box)

func _cycle_skill_level():
	_skill_level = (_skill_level % 4) + 1
	GameData.set_skill_level("train", _skill_level)
	_level_btn.text = "Lvl " + str(_skill_level)
	_start_new_train()

func _is_valid_step_mask(mask_val: int) -> bool:
	match _skill_level:
		1:
			return mask_val == 3
		2:
			return mask_val == 6
		3:
			return mask_val == 3 or mask_val == 5
		4:
			return mask_val == 3 or mask_val == 5 or mask_val == 6
	return mask_val == 3

func _build_target_chain() -> Array[String]:
	var pool = GameData.cvc_words.duplicate()
	if pool.is_empty():
		return ["cat", "bat", "hat", "mat"]
	for attempt in range(40):
		var start_word = pool[randi() % pool.size()]
		var chain: Array[String] = [start_word]
		var used: Dictionary = {start_word: true}
		if _extend_chain(chain, used, pool):
			return chain
	return ["cat", "bat", "hat", "mat"]

func _extend_chain(chain: Array[String], used: Dictionary, pool: Array[String]) -> bool:
	if chain.size() >= CHAIN_LENGTH:
		return true
	var current_word = chain[chain.size() - 1]
	var neighbors: Array[String] = []
	for candidate in pool:
		if used.has(candidate):
			continue
		var mask_val = GameData.get_word_match_mask(current_word, candidate)
		if _is_valid_step_mask(mask_val):
			neighbors.append(candidate)
	neighbors.shuffle()
	for next_word in neighbors:
		chain.append(next_word)
		used[next_word] = true
		if _extend_chain(chain, used, pool):
			return true
		chain.pop_back()
		used.erase(next_word)
	return false

func _start_new_train():
	var level_titles = [
		"Train Lvl 1: Change 1st Letter",
		"Train Lvl 2: Change Last Letter",
		"Train Lvl 3: Change 1st or Middle",
		"Train Lvl 4: Change Any 1 Letter"
	]
	_rule_label.text = level_titles[_skill_level - 1]
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_target_chain = _build_target_chain()
	_player_chain = [_target_chain[0]]
	_step_index = 1
	_is_round_active = true
	_feedback_label.text = "Pick the next crate (Car %d of %d)" % [_step_index + 1, CHAIN_LENGTH]
	_refresh_chain_display()
	_populate_candidates()
	var start_clip = GameData.get_word_audio_clip(_player_chain[0])
	if not start_clip.is_empty():
		SpeechQueue.play_sequence([start_clip])

func _refresh_chain_display():
	var display_parts: Array[String] = []
	for car_idx in range(CHAIN_LENGTH):
		if car_idx < _player_chain.size():
			display_parts.append(_player_chain[car_idx].to_upper())
		else:
			display_parts.append("___")
	_chain_label.text = " -> ".join(display_parts)

func _populate_candidates():
	for child in _candidates_box.get_children():
		child.queue_free()
	if _step_index >= _target_chain.size():
		return
	var current_word = _player_chain[_player_chain.size() - 1]
	var winner_word = _target_chain[_step_index]
	var distractors_slot4: Array[String] = []
	var distractors_slot2: Array[String] = []
	var distractors_slot1: Array[String] = []
	var fallback_distractors: Array[String] = []
	for word_item in GameData.cvc_words:
		if _player_chain.has(word_item) or word_item == winner_word:
			continue
		var mask_val = GameData.get_word_match_mask(current_word, word_item)
		if mask_val == 4:
			distractors_slot4.append(word_item)
		elif mask_val == 2:
			distractors_slot2.append(word_item)
		elif mask_val == 1:
			distractors_slot1.append(word_item)
		elif not _is_valid_step_mask(mask_val):
			fallback_distractors.append(word_item)
	distractors_slot4.shuffle()
	distractors_slot2.shuffle()
	distractors_slot1.shuffle()
	fallback_distractors.shuffle()

	_candidate_words = [winner_word]
	var chosen_distractors: Array[String] = []
	for pool_arr in [distractors_slot4, distractors_slot2, distractors_slot1, fallback_distractors]:
		for item in pool_arr:
			if chosen_distractors.size() >= 2:
				break
			if not chosen_distractors.has(item):
				chosen_distractors.append(item)
				break
		if chosen_distractors.size() >= 2:
			break
	while chosen_distractors.size() < 2 and not fallback_distractors.is_empty():
		var extra = fallback_distractors.pop_back()
		if not chosen_distractors.has(extra):
			chosen_distractors.append(extra)
	for dist_word in chosen_distractors:
		_candidate_words.append(dist_word)
	_candidate_words.shuffle()

	for crate_idx in range(_candidate_words.size()):
		var candidate_word = _candidate_words[crate_idx]
		var car_btn = Button.new()
		car_btn.text = "%d: %s" % [crate_idx + 1, candidate_word.to_upper()]
		car_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		car_btn.add_theme_font_size_override("font_size", 16)
		car_btn.pressed.connect(_on_candidate_pressed.bind(candidate_word))
		_candidates_box.add_child(car_btn)

func _on_candidate_pressed(selected_word: String):
	if not _is_round_active or _step_index >= _target_chain.size():
		return
	var current_word = _player_chain[_player_chain.size() - 1]
	var mask_val = GameData.get_word_match_mask(current_word, selected_word)
	if selected_word == _target_chain[_step_index] or _is_valid_step_mask(mask_val):
		_player_chain.append(selected_word)
		_step_index += 1
		_score += 15 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
		_refresh_chain_display()
		var word_clip = GameData.get_word_audio_clip(selected_word)
		if _player_chain.size() >= CHAIN_LENGTH:
			_complete_round(word_clip)
			return
		_feedback_label.text = "Nice! Pick Car %d of %d" % [_step_index + 1, CHAIN_LENGTH]
		var cues: Array = ["TRAIN:3000"]
		if not word_clip.is_empty():
			cues.append(word_clip)
		SpeechQueue.play_sequence(cues)
		_populate_candidates()
	else:
		_feedback_label.text = "%s does not match the rule from %s" % [selected_word.to_upper(), current_word.to_upper()]
		SpeechQueue.play_sequence(["POPUP:22001"])

func _complete_round(last_clip: String):
	_is_round_active = false
	_rounds_done += 1
	GameData.record_round_completed("train", 45 * _skill_level)
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_feedback_label.text = "All aboard! Train complete!"
	var cues: Array = ["TRAIN:3000"]
	if not last_clip.is_empty():
		cues.append(last_clip)
	SpeechQueue.play_sequence(cues)
	await get_tree().create_timer(1.4).timeout
	if is_inside_tree():
		_start_new_train()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_3:
			var idx = event.keycode - KEY_1
			if idx < _candidate_words.size():
				_on_candidate_pressed(_candidate_words[idx])
		elif event.keycode == KEY_R and not _player_chain.is_empty():
			var clip = GameData.get_word_audio_clip(_player_chain[_player_chain.size() - 1])
			if not clip.is_empty():
				SpeechQueue.play_sequence([clip])
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
