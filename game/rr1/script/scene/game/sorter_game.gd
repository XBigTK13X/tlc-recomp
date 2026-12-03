extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _active_slot_index: int = 0
var _active_mask: String = ""
var _skill_level: int = 1
var _current_word: String = ""
var _score: int = 0
var _streak: int = 0
var _card_y: float = 96.0
var _card_speed: float = 28.0
var _is_round_active: bool = true

var _rule_label: Label = null
var _score_label: Label = null
var _word_card: PanelContainer = null
var _word_label: Label = null
var _feedback_label: Label = null
var _mascot_sprite: Node2D = null

func _ready():
	_build_background()
	_build_mascot()
	_build_ui()
	_select_rule(0, 1)
	_spawn_next_word()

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
	_score_label.text = "Score: 0"
	_score_label.add_theme_font_size_override("font_size", 11)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	var level_btn = Button.new()
	level_btn.text = "Lvl 1"
	level_btn.add_theme_font_size_override("font_size", 10)
	level_btn.pressed.connect(func():
		var next_level = (_skill_level % 4) + 1
		level_btn.text = "Lvl " + str(next_level)
		_select_rule((_active_slot_index + 1) % 3, next_level)
		_spawn_next_word()
	)
	top_bar.add_child(level_btn)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_word_card = PanelContainer.new()
	_word_card.position = Vector2(196, 96)
	_word_card.size = Vector2(120, 56)
	ui_layer.add_child(_word_card)

	_word_label = Label.new()
	_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_word_label.add_theme_font_size_override("font_size", 24)
	_word_card.add_child(_word_label)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(106, 286)
	_feedback_label.size = Vector2(300, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 12)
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

func _select_rule(slot_index: int, skill_level: int):
	_active_slot_index = clampi(slot_index, 0, 2)
	_skill_level = clampi(skill_level, 1, 4)
	_card_speed = 20.0 + float(_skill_level) * 12.0
	if _active_slot_index < GameData.sorter_masks.size():
		_active_mask = GameData.sorter_masks[_active_slot_index]
	else:
		_active_mask = "11111111111111111111111111"
	var slot_names = ["Start Letter", "Middle Vowel", "End Letter"]
	var allowed_preview = _format_allowed_letters(_active_mask)
	_rule_label.text = "Rule: %s [%s]" % [slot_names[_active_slot_index], allowed_preview]

func _format_allowed_letters(mask_string: String) -> String:
	var letters: Array[String] = []
	for char_index in range(mini(mask_string.length(), 26)):
		if mask_string[char_index] == "1":
			letters.append(String.chr("a".unicode_at(0) + char_index))
	if letters.size() > 7:
		return "".join(letters.slice(0, 7)) + "..."
	return "".join(letters)

func _spawn_next_word():
	if GameData.cvc_words.is_empty():
		_current_word = "cat"
	else:
		var random_index = randi() % GameData.cvc_words.size()
		_current_word = GameData.cvc_words[random_index]
	_word_label.text = _current_word.to_upper()
	_card_y = 76.0
	_word_card.position = Vector2(196, _card_y)
	_is_round_active = true

func _process(delta: float):
	if not _is_round_active:
		return
	_card_y += _card_speed * delta
	_word_card.position.y = _card_y
	if _card_y >= 245.0:
		_feedback_label.text = "Missed: " + _current_word.to_upper()
		_streak = 0
		_spawn_next_word()

func _submit_choice(player_kept: bool):
	if not _is_round_active:
		return
	var does_match = GameData.word_matches_sorter_mask(_current_word, _active_slot_index, _active_mask)
	if player_kept == does_match:
		_score += 10 * _skill_level
		_streak += 1
		_feedback_label.text = "Correct! " + _current_word.to_upper()
		SpeechQueue.play_sequence(["SORT:4000"])
	else:
		_streak = 0
		_feedback_label.text = "Oops! Try next word"
		SpeechQueue.play_sequence(["POPUP:22001"])
	_score_label.text = "Score: " + str(_score)
	_spawn_next_word()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_submit_choice(true)
		elif event.keycode == KEY_RIGHT:
			_submit_choice(false)
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
