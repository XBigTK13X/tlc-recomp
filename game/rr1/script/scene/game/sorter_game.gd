extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const ROUND_TARGET_KEEP = 5

var _active_slot_index: int = 0
var _target_letter: String = "b"
var _pattern: String = "b__"
var _skill_level: int = 1
var _current_word: String = ""
var _current_is_winner: bool = true
var _score: int = 0
var _rounds_done: int = 0
var _card_y: float = 76.0
var _card_speed: float = 28.0
var _is_round_active: bool = true
var _used_words: Dictionary = {}
var _keep_tray: Array[String] = []
var _trash_tray: Array[String] = []

var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _word_card: PanelContainer = null
var _word_label: Label = null
var _keep_tray_label: Label = null
var _trash_tray_label: Label = null
var _feedback_label: Label = null
var _mascot_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("sorter")
	_rounds_done = GameData.get_completed_rounds("sorter")
	_build_background()
	_build_mascot()
	_build_ui()
	_start_new_round()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("SORT256", 4000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_mascot():
	_mascot_sprite = ASEQ_SPRITE_SCENE.instantiate()
	_mascot_sprite.position = Vector2(36, 220)
	if _mascot_sprite.load_sheet("SORT256", 4010):
		_mascot_sprite.play_track(0, true)
	add_child(_mascot_sprite)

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
	_rule_label.add_theme_font_size_override("font_size", 11)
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

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_keep_tray_label = Label.new()
	_keep_tray_label.position = Vector2(16, 46)
	_keep_tray_label.size = Vector2(140, 120)
	_keep_tray_label.add_theme_font_size_override("font_size", 10)
	_keep_tray_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.78, 1.0))
	_keep_tray_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_keep_tray_label)

	_trash_tray_label = Label.new()
	_trash_tray_label.position = Vector2(356, 46)
	_trash_tray_label.size = Vector2(140, 120)
	_trash_tray_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_trash_tray_label.add_theme_font_size_override("font_size", 10)
	_trash_tray_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.75, 1.0))
	_trash_tray_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_trash_tray_label)

	_word_card = PanelContainer.new()
	_word_card.position = Vector2(196, 76)
	_word_card.size = Vector2(120, 56)
	ui_layer.add_child(_word_card)

	_word_label = Label.new()
	_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_word_label.add_theme_font_size_override("font_size", 24)
	_word_card.add_child(_word_label)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(86, 286)
	_feedback_label.size = Vector2(340, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

	var action_bar = HBoxContainer.new()
	action_bar.position = Vector2(126, 322)
	action_bar.size = Vector2(260, 34)
	action_bar.add_theme_constant_override("separation", 18)
	ui_layer.add_child(action_bar)

	var keep_btn = Button.new()
	keep_btn.text = "Keep (Matches)"
	keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep_btn.add_theme_font_size_override("font_size", 11)
	keep_btn.pressed.connect(func(): _submit_choice(true))
	action_bar.add_child(keep_btn)

	var trash_btn = Button.new()
	trash_btn.text = "Trash (No Match)"
	trash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trash_btn.add_theme_font_size_override("font_size", 11)
	trash_btn.pressed.connect(func(): _submit_choice(false))
	action_bar.add_child(trash_btn)

func _cycle_skill_level():
	_set_skill_level((_skill_level % 4) + 1)

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("sorter", _skill_level)
	_level_btn.text = "Lvl " + str(_skill_level)
	_start_new_round()

func _start_new_round():
	_used_words.clear()
	_keep_tray.clear()
	_trash_tray.clear()
	_card_speed = 18.0 + float(_skill_level) * 10.0
	_pick_round_pattern()
	_refresh_hud()
	_spawn_next_word()

func _pick_round_pattern():
	var chosen_slot = 0
	if _skill_level == 1:
		chosen_slot = 0
	elif _skill_level == 2:
		chosen_slot = 2
	elif _skill_level == 3:
		chosen_slot = 1
	else:
		chosen_slot = randi() % 3
	_active_slot_index = chosen_slot
	var mask_string = "11111111111111111111111111"
	if chosen_slot < GameData.sorter_masks.size():
		mask_string = GameData.sorter_masks[chosen_slot]
	var allowed_letters: Array[String] = []
	for char_idx in range(mini(mask_string.length(), 26)):
		if mask_string[char_idx] == "1":
			var candidate_letter = String.chr("a".unicode_at(0) + char_idx)
			var test_pattern = _build_pattern(chosen_slot, candidate_letter)
			if _count_matching_words(test_pattern) >= ROUND_TARGET_KEEP:
				allowed_letters.append(candidate_letter)
	if allowed_letters.is_empty():
		_target_letter = "a"
	else:
		_target_letter = allowed_letters[randi() % allowed_letters.size()]
	_pattern = _build_pattern(chosen_slot, _target_letter)

func _build_pattern(slot_index: int, letter: String) -> String:
	var chars = ["_", "_", "_"]
	chars[slot_index] = letter.to_lower()
	return "".join(chars)

func _count_matching_words(pattern_text: String) -> int:
	var total = 0
	for word_value in GameData.cvc_words:
		if _word_matches_pattern(word_value, pattern_text):
			total += 1
	return total

func _word_matches_pattern(word_value: String, pattern_text: String) -> bool:
	if word_value.length() != 3 or pattern_text.length() != 3:
		return false
	var lower_word = word_value.to_lower()
	if _skill_level == 4:
		for char_idx in range(3):
			if pattern_text[char_idx] != "_" and lower_word[char_idx] == pattern_text[char_idx]:
				return true
		return false
	for char_idx in range(3):
		if pattern_text[char_idx] != "_" and lower_word[char_idx] != pattern_text[char_idx]:
			return false
	return true

func _refresh_hud():
	var slot_names = ["Starts With", "Middle Vowel", "Ends With"]
	var rule_title = "Mixed" if _skill_level == 4 else slot_names[_active_slot_index]
	_rule_label.text = "Rule: %s '%s' (%s)" % [rule_title, _target_letter.to_upper(), _pattern.to_upper()]
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	var keep_lines: Array[String] = ["KEEP (%d/%d):" % [_keep_tray.size(), ROUND_TARGET_KEEP]]
	for word_item in _keep_tray:
		keep_lines.append("  " + word_item.to_upper())
	_keep_tray_label.text = "\n".join(keep_lines)
	var trash_lines: Array[String] = ["TRASH (%d/5):" % _trash_tray.size()]
	for word_item in _trash_tray:
		trash_lines.append(word_item.to_upper() + "  ")
	_trash_tray_label.text = "\n".join(trash_lines)

func _spawn_next_word():
	var winners: Array[String] = []
	var losers: Array[String] = []
	for word_value in GameData.cvc_words:
		if _used_words.has(word_value):
			continue
		if _word_matches_pattern(word_value, _pattern):
			winners.append(word_value)
		else:
			losers.append(word_value)
	if winners.is_empty() or losers.is_empty():
		_used_words.clear()
		for word_value in GameData.cvc_words:
			if _word_matches_pattern(word_value, _pattern):
				winners.append(word_value)
			else:
				losers.append(word_value)
	var pick_winner = (randi() % 100) < 60
	if pick_winner and not winners.is_empty():
		_current_word = winners[randi() % winners.size()]
		_current_is_winner = true
	elif not losers.is_empty():
		_current_word = losers[randi() % losers.size()]
		_current_is_winner = false
	elif not winners.is_empty():
		_current_word = winners[randi() % winners.size()]
		_current_is_winner = true
	else:
		_current_word = "cat"
		_current_is_winner = _word_matches_pattern(_current_word, _pattern)
	_used_words[_current_word] = true
	_word_label.text = _current_word.to_upper()
	_card_y = 76.0
	_word_card.position = Vector2(196, _card_y)
	_is_round_active = true
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if not word_clip.is_empty():
		SpeechQueue.play_sequence([word_clip])

func _process(delta: float):
	if not _is_round_active:
		return
	_card_y += _card_speed * delta
	_word_card.position.y = _card_y
	if _card_y >= 245.0:
		_feedback_label.text = "Missed: " + _current_word.to_upper()
		_spawn_next_word()

func _submit_choice(player_kept: bool):
	if not _is_round_active:
		return
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if player_kept == _current_is_winner:
		_score += 10 * _skill_level
		if player_kept:
			_keep_tray.append(_current_word)
		elif _trash_tray.size() < 5:
			_trash_tray.append(_current_word)
		_feedback_label.text = "Correct! " + _current_word.to_upper()
		var cues: Array = ["SORT:4000"]
		if not word_clip.is_empty():
			cues.append(word_clip)
		SpeechQueue.play_sequence(cues)
		_refresh_hud()
		if _keep_tray.size() >= ROUND_TARGET_KEEP:
			_complete_round()
			return
	else:
		_feedback_label.text = "Oops! %s does %s" % [_current_word.to_upper(), "match" if _current_is_winner else "not match"]
		SpeechQueue.play_sequence(["POPUP:22001"])
	_spawn_next_word()

func _complete_round():
	_is_round_active = false
	_rounds_done += 1
	GameData.record_round_completed("sorter", 50 * _skill_level)
	_feedback_label.text = "Round complete! Starting new rule..."
	SpeechQueue.play_sequence(["SORT:4000"])
	await get_tree().create_timer(1.2).timeout
	if is_inside_tree():
		_start_new_round()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_submit_choice(true)
		elif event.keycode == KEY_RIGHT:
			_submit_choice(false)
		elif event.keycode == KEY_R:
			var word_clip = GameData.get_word_audio_clip(_current_word)
			if not word_clip.is_empty():
				SpeechQueue.play_sequence([word_clip])
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
