extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _slot_letters: Array[Array] = [[], [], []]
var _slot_indices: Array[int] = [0, 0, 0]
var _target_word: String = "cat"
var _score: int = 0
var _label_sprite_ids: Array = []

var _slot_buttons: Array[Button] = []
var _target_label: Label = null
var _score_label: Label = null
var _feedback_label: Label = null
var _object_sprite: Node2D = null

func _ready():
	_init_slots()
	_label_sprite_ids = GameData.get_sprite_ids_for_source("LABEL256")
	_build_background()
	_build_object_sprite()
	_build_ui()
	_pick_new_target()

func _init_slots():
	for slot_idx in range(3):
		var allowed = GameData.get_allowed_letters_for_slot(slot_idx)
		if allowed.is_empty():
			allowed = ["a", "b", "c"]
		_slot_letters[slot_idx] = allowed
		_slot_indices[slot_idx] = 0

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("LABEL256", 5000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_object_sprite():
	_object_sprite = ASEQ_SPRITE_SCENE.instantiate()
	_object_sprite.position = Vector2(206, 74)
	add_child(_object_sprite)

func _build_ui():
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 6)
	top_bar.size = Vector2(496, 24)
	top_bar.add_theme_constant_override("separation", 6)
	ui_layer.add_child(top_bar)

	var title_label = Label.new()
	title_label.text = "Word Factory"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 11)
	title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(title_label)

	_score_label = Label.new()
	_score_label.text = "Score: 0"
	_score_label.add_theme_font_size_override("font_size", 11)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	var hub_btn = Button.new()
	hub_btn.text = "Hub"
	hub_btn.add_theme_font_size_override("font_size", 10)
	hub_btn.pressed.connect(func(): Scenes.goto(Scenes.STATION_HUB))
	top_bar.add_child(hub_btn)

	_target_label = Label.new()
	_target_label.position = Vector2(136, 176)
	_target_label.size = Vector2(240, 24)
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.add_theme_font_size_override("font_size", 13)
	_target_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_target_label)

	var slots_row = HBoxContainer.new()
	slots_row.position = Vector2(146, 210)
	slots_row.size = Vector2(220, 62)
	slots_row.add_theme_constant_override("separation", 12)
	ui_layer.add_child(slots_row)

	_slot_buttons.clear()
	for slot_idx in range(3):
		var slot_btn = Button.new()
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.add_theme_font_size_override("font_size", 26)
		slot_btn.pressed.connect(_cycle_slot.bind(slot_idx))
		slots_row.add_child(slot_btn)
		_slot_buttons.append(slot_btn)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(106, 284)
	_feedback_label.size = Vector2(300, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

	var controls_row = HBoxContainer.new()
	controls_row.position = Vector2(146, 318)
	controls_row.size = Vector2(220, 32)
	controls_row.add_theme_constant_override("separation", 12)
	ui_layer.add_child(controls_row)

	var check_btn = Button.new()
	check_btn.text = "Check Word"
	check_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check_btn.add_theme_font_size_override("font_size", 11)
	check_btn.pressed.connect(_check_word)
	controls_row.add_child(check_btn)

	var next_btn = Button.new()
	next_btn.text = "Next Target"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.add_theme_font_size_override("font_size", 11)
	next_btn.pressed.connect(_pick_new_target)
	controls_row.add_child(next_btn)

func _pick_new_target():
	var valid_words = GameData.filter_words_by_slot_masks(
		GameData.slot_masks[0] if GameData.slot_masks.size() > 0 else "",
		GameData.slot_masks[1] if GameData.slot_masks.size() > 1 else "",
		GameData.slot_masks[2] if GameData.slot_masks.size() > 2 else ""
	)
	if valid_words.is_empty():
		_target_word = "cat"
	else:
		_target_word = valid_words[randi() % valid_words.size()]
	_target_label.text = "Spell: " + _target_word.to_upper()
	_feedback_label.text = "Click letters to build the word"
	for slot_idx in range(3):
		_slot_indices[slot_idx] = 0
	if not _label_sprite_ids.is_empty():
		var sprite_id = int(_label_sprite_ids[randi() % _label_sprite_ids.size()])
		if _object_sprite.load_sheet("LABEL256", sprite_id):
			_object_sprite.show_cel(0)
	_refresh_slot_buttons()

func _cycle_slot(slot_idx: int):
	var allowed: Array = _slot_letters[slot_idx]
	if allowed.is_empty():
		return
	_slot_indices[slot_idx] = (_slot_indices[slot_idx] + 1) % allowed.size()
	_refresh_slot_buttons()

func _refresh_slot_buttons():
	for slot_idx in range(3):
		var allowed: Array = _slot_letters[slot_idx]
		var letter = str(allowed[_slot_indices[slot_idx]])
		_slot_buttons[slot_idx].text = letter.to_upper()

func _get_assembled_word() -> String:
	var built = ""
	for slot_idx in range(3):
		var allowed: Array = _slot_letters[slot_idx]
		built += str(allowed[_slot_indices[slot_idx]])
	return built.to_lower()

func _check_word():
	var assembled = _get_assembled_word()
	if assembled == _target_word:
		_score += 20
		_score_label.text = "Score: " + str(_score)
		_feedback_label.text = "Great! " + assembled.to_upper() + " matches!"
		SpeechQueue.play_sequence(["LABEL:5000"])
		_pick_new_target()
	elif GameData.cvc_words.has(assembled):
		_feedback_label.text = assembled.to_upper() + " is a word, try " + _target_word.to_upper()
		SpeechQueue.play_sequence(["POPUP:22000"])
	else:
		_feedback_label.text = assembled.to_upper() + " is not the target word"
		SpeechQueue.play_sequence(["POPUP:22001"])

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
		elif event.keycode == KEY_ENTER:
			_check_word()
