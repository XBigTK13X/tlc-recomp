extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const CHAIN_LENGTH = 4

const CRATE_SLOT_POSITIONS = [Vector2(135, 141), Vector2(235, 141), Vector2(335, 141)]
const EMPTY_CRATE_IDS = [3040, 3041, 3042, 3002, 3012, 3022, 3004, 3014, 3024, 3006, 3016, 3026, 3035]
const CAR_CHASSIS_IDS = [3036, 3100, 3110, 3130]
const CAR_CRATE_IDS = [3101, 3102, 3103, 3111, 3112, 3113, 3131, 3132]
const CRANE_IDS = [3001, 3003, 3005, 3011, 3013, 3021, 3023, 3025, 3031, 3033, 3034]
const SMOKE_IDS = [3029, 3030, 3104, 3115, 3129]
const MOUSE_TRAIN_IDS = [3220, 3221, 3222]

var _skill_level: int = 1
var _target_chain: Array[String] = []
var _player_chain: Array[String] = []
var _step_index: int = 1
var _candidate_words: Array[String] = []
var _score: int = 0
var _rounds_done: int = 0
var _is_round_active: bool = true

var _popup_overlay: CanvasLayer = null
var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _feedback_label: Label = null
var _candidates_layer: Node2D = null
var _train_layer: Node2D = null
var _cab_sprite: Node2D = null
var _crane_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _conductor_sprite: Node2D = null
var _smoke_sprite: Node2D = null
var _car_word_labels: Array[Label] = []

func _ready():
	_skill_level = GameData.get_skill_level("train")
	_rounds_done = GameData.get_completed_rounds("train")
	_build_background()
	_build_stage_actors()
	_build_ui()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("train")
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_train()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("TRAIN256", 3000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_crane_sprite = _spawn_aseq(3001, Vector2(0, -4), false)
	_crane_sprite.visible = false
	_cab_sprite = _spawn_aseq(3015, Vector2(18, 214), true)
	_smoke_sprite = _spawn_aseq(3030, Vector2(36, 170), false)
	_smoke_sprite.visible = false
	_mouse_sprite = _spawn_aseq(3222, Vector2(18, 84), true)
	_conductor_sprite = _spawn_aseq(3210, Vector2(422, 36), false)

	_train_layer = Node2D.new()
	add_child(_train_layer)
	_candidates_layer = Node2D.new()
	add_child(_candidates_layer)

	for car_idx in range(CHAIN_LENGTH):
		var car_x = 104 + car_idx * 100
		_spawn_aseq(CAR_CHASSIS_IDS[car_idx], Vector2(car_x, 274), false, _train_layer)
		_spawn_aseq(CAR_CRATE_IDS[car_idx], Vector2(car_x + 3, 232), false, _train_layer)
		var word_lbl = Label.new()
		word_lbl.position = Vector2(car_x + 6, 240)
		word_lbl.size = Vector2(86, 30)
		word_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word_lbl.add_theme_font_size_override("font_size", 18)
		word_lbl.add_theme_color_override("font_color", Color(0.15, 0.08, 0.02, 1.0))
		_train_layer.add_child(word_lbl)
		_car_word_labels.append(word_lbl)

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
	new_btn.pressed.connect(_start_new_train)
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
	_feedback_label.position = Vector2(46, 336)
	_feedback_label.size = Vector2(420, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("TRAIN256", res_id):
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
	return sprite_node

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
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
	for ii in range(40):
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
	_smoke_sprite.visible = false
	_crane_sprite.visible = false
	_feedback_label.text = "Load the next crate (Car %d of %d)" % [_step_index + 1, CHAIN_LENGTH]
	_refresh_chain_display()
	_populate_candidates()
	var start_clip = GameData.get_word_audio_clip(_player_chain[0])
	var cues: Array = ["TRAIN:3000"]
	if not start_clip.is_empty():
		cues.append(start_clip)
	SpeechQueue.play_sequence(cues)

func _refresh_chain_display():
	for car_idx in range(CHAIN_LENGTH):
		if car_idx < _player_chain.size():
			_car_word_labels[car_idx].text = _player_chain[car_idx].to_upper()
		else:
			_car_word_labels[car_idx].text = "___"

func _populate_candidates():
	for child in _candidates_layer.get_children():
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
		var crate_pos = CRATE_SLOT_POSITIONS[crate_idx]
		var crate_root = Node2D.new()
		crate_root.position = crate_pos
		_candidates_layer.add_child(crate_root)

		var crate_id = EMPTY_CRATE_IDS[(crate_idx + _step_index) % EMPTY_CRATE_IDS.size()]
		var crate_sprite = _spawn_aseq(crate_id, Vector2.ZERO, false, crate_root)
		var crate_lbl = Label.new()
		crate_lbl.position = Vector2(4, 8)
		crate_lbl.size = Vector2(90, 32)
		crate_lbl.text = "%d: %s" % [crate_idx + 1, candidate_word.to_upper()]
		crate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		crate_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		crate_lbl.add_theme_font_size_override("font_size", 17)
		crate_lbl.add_theme_color_override("font_color", Color(0.15, 0.08, 0.02, 1.0))
		crate_root.add_child(crate_lbl)

		var area = Area2D.new()
		area.position = Vector2(48, 24)
		area.input_pickable = true
		crate_root.add_child(area)
		var shape = RectangleShape2D.new()
		shape.size = Vector2(96, 48)
		var col = CollisionShape2D.new()
		col.shape = shape
		area.add_child(col)
		area.mouse_entered.connect(func():
			crate_sprite.modulate = Color(1.0, 0.95, 0.6, 1.0)
			var hover_clip = GameData.get_word_audio_clip(candidate_word)
			if not hover_clip.is_empty():
				SpeechQueue.play_if_idle([hover_clip])
		)
		area.mouse_exited.connect(func():
			crate_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		)
		area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_on_candidate_pressed(candidate_word, crate_idx)
			elif event is InputEventScreenTouch and event.pressed:
				_on_candidate_pressed(candidate_word, crate_idx)
		)

func _on_candidate_pressed(selected_word: String, crate_idx: int = 0):
	if not _is_round_active or _step_index >= _target_chain.size() or _popup_overlay.is_open():
		return
	var current_word = _player_chain[_player_chain.size() - 1]
	var mask_val = GameData.get_word_match_mask(current_word, selected_word)
	if selected_word == _target_chain[_step_index] or _is_valid_step_mask(mask_val):
		_player_chain.append(selected_word)
		_step_index += 1
		_score += 15 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
		_refresh_chain_display()
		_crane_sprite.load_sheet("TRAIN256", CRANE_IDS[(crate_idx + _step_index) % CRANE_IDS.size()])
		_crane_sprite.visible = true
		_crane_sprite.play_track(0, false)
		_mouse_sprite.load_sheet("TRAIN256", MOUSE_TRAIN_IDS[_step_index % MOUSE_TRAIN_IDS.size()])
		_mouse_sprite.play_track(0, false)
		_cab_sprite.load_sheet("TRAIN256", 3200 if (_step_index % 2 == 0) else 3015)
		_cab_sprite.play_track(0, true)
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
		_conductor_sprite.load_sheet("TRAIN256", 3230)
		_conductor_sprite.play_track(0, false)
		_popup_overlay.play_wrong_answer_cue()

func _complete_round(last_clip: String):
	_is_round_active = false
	_rounds_done += 1
	GameData.record_round_completed("train", 45 * _skill_level)
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_feedback_label.text = "All aboard! Train complete!"
	_smoke_sprite.load_sheet("TRAIN256", SMOKE_IDS[_rounds_done % SMOKE_IDS.size()])
	_smoke_sprite.visible = true
	_smoke_sprite.play_track(0, true)
	var cues: Array = ["TRAIN:3000"]
	if not last_clip.is_empty():
		cues.append(last_clip)
	cues.append("TRAIN:3300")
	SpeechQueue.play_sequence(cues)
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree():
		_start_new_train()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_3:
			var idx = event.keycode - KEY_1
			if idx < _candidate_words.size():
				_on_candidate_pressed(_candidate_words[idx], idx)
		elif event.keycode == KEY_R and not _player_chain.is_empty():
			var clip = GameData.get_word_audio_clip(_player_chain[_player_chain.size() - 1])
			if not clip.is_empty():
				SpeechQueue.play_sequence([clip])
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
