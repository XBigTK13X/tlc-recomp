extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _word_chain: Array[String] = []
var _candidate_words: Array[String] = []
var _score: int = 0

var _chain_label: Label = null
var _score_label: Label = null
var _feedback_label: Label = null
var _candidates_box: HBoxContainer = null
var _train_sprite: Node2D = null

func _ready():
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

	var title_label = Label.new()
	title_label.text = "Word Train (Change 1 Letter)"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 11)
	title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(title_label)

	_score_label = Label.new()
	_score_label.text = "Score: 0"
	_score_label.add_theme_font_size_override("font_size", 11)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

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
	_candidates_box.position = Vector2(36, 294)
	_candidates_box.size = Vector2(440, 48)
	_candidates_box.add_theme_constant_override("separation", 10)
	ui_layer.add_child(_candidates_box)

func _start_new_train():
	var start_word = "cat"
	if not GameData.cvc_words.is_empty():
		start_word = GameData.cvc_words[randi() % GameData.cvc_words.size()]
	_word_chain = [start_word]
	_feedback_label.text = "Pick a car that differs by 1 letter from " + start_word.to_upper()
	_refresh_chain_display()
	_populate_candidates()

func _refresh_chain_display():
	var upper_parts: Array[String] = []
	var visible_slice = _word_chain.slice(maxi(0, _word_chain.size() - 5), _word_chain.size())
	for word_item in visible_slice:
		upper_parts.append(word_item.to_upper())
	_chain_label.text = " -> ".join(upper_parts)

func _populate_candidates():
	for child in _candidates_box.get_children():
		child.queue_free()
	var current_word = _word_chain[_word_chain.size() - 1]
	var valid_neighbors: Array[String] = []
	var distractors: Array[String] = []
	for word_item in GameData.cvc_words:
		if _word_chain.has(word_item):
			continue
		if GameData.words_differ_by_one_letter(current_word, word_item):
			valid_neighbors.append(word_item)
		else:
			distractors.append(word_item)
	valid_neighbors.shuffle()
	distractors.shuffle()
	_candidate_words.clear()
	if not valid_neighbors.is_empty():
		_candidate_words.append(valid_neighbors[0])
	if valid_neighbors.size() > 1:
		_candidate_words.append(valid_neighbors[1])
	for distractor_word in distractors:
		if _candidate_words.size() >= 4:
			break
		_candidate_words.append(distractor_word)
	_candidate_words.shuffle()

	for candidate_word in _candidate_words:
		var car_btn = Button.new()
		car_btn.text = candidate_word.to_upper()
		car_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		car_btn.add_theme_font_size_override("font_size", 16)
		car_btn.pressed.connect(_on_candidate_pressed.bind(candidate_word))
		_candidates_box.add_child(car_btn)

func _on_candidate_pressed(selected_word: String):
	var current_word = _word_chain[_word_chain.size() - 1]
	if GameData.words_differ_by_one_letter(current_word, selected_word):
		_word_chain.append(selected_word)
		_score += 15
		_score_label.text = "Score: " + str(_score)
		_feedback_label.text = "Nice! %s -> %s" % [current_word.to_upper(), selected_word.to_upper()]
		SpeechQueue.play_sequence(["TRAIN:3000"])
		_refresh_chain_display()
		_populate_candidates()
	else:
		_feedback_label.text = "%s does not differ by 1 letter from %s" % [selected_word.to_upper(), current_word.to_upper()]
		SpeechQueue.play_sequence(["POPUP:22001"])

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
