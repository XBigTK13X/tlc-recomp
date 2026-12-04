extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const CHAIN_LENGTH = 4
const CRATE_SLOT_POSITIONS = [Vector2(135, 141), Vector2(236, 141), Vector2(335, 141)]
const IDLE_CRATE_IDS = [3040, 3041, 3042]
const STEP_CRANE_MATRIX = [
	[3001, 3011, 3021],
	[3003, 3013, 3023],
	[3005, 3015, 3025]
]
const STEP_CRATE_MATRIX = [
	[3002, 3012, 3022],
	[3004, 3014, 3024],
	[3006, 3016, 3026]
]
const CAR_LABEL_POSITIONS = [
	Vector2(142, 276),
	Vector2(259, 276),
	Vector2(361, 276),
	Vector2(461, 276)
]

var _skill_level: int = 1
var _target_chain: Array[String] = []
var _player_chain: Array[String] = []
var _step_index: int = 1
var _candidate_words: Array[String] = []
var _disabled_crates: Array[bool] = [false, false, false]
var _wrong_strikes: int = 0
var _is_round_active: bool = true

var _popup_overlay: CanvasLayer = null
var _candidates_layer: Node2D = null
var _train_sprite: Node2D = null
var _crane_sprite: Node2D = null
var _active_crate_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _conductor_sprite: Node2D = null
var _car_word_labels: Array = []

func _ready():
	_skill_level = GameData.get_skill_level("train")
	_build_background()
	_build_stage_actors()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("train")
	_popup_overlay.set_screen_palette(3000)
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_train()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("TRAIN256", 3000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_train_sprite = _spawn_aseq(3036, Vector2.ZERO, false, null, true)
	_train_sprite.stop()
	_train_sprite.custom_command.connect(_on_train_custom_command)

	_crane_sprite = _spawn_aseq(3001, Vector2(0, -4), false)
	_crane_sprite.visible = false
	_crane_sprite.custom_command.connect(_on_crane_custom_command)

	_active_crate_sprite = _spawn_aseq(3002, CRATE_SLOT_POSITIONS[0], false)
	_active_crate_sprite.visible = false
	_active_crate_sprite.custom_command.connect(_on_active_crate_custom_command)

	_mouse_sprite = _spawn_aseq(3222, Vector2.ZERO, false, null, true)
	_add_hit_zone(self, Vector2(229, 162), Vector2(68, 92), func(): _popup_overlay.open_menu())

	_conductor_sprite = _spawn_aseq(3210, Vector2(422, 36), false)

	_candidates_layer = Node2D.new()
	add_child(_candidates_layer)

	for car_idx in range(CHAIN_LENGTH):
		var word_lbl = NFNT_LABEL_SCRIPT.new()
		word_lbl.position = CAR_LABEL_POSITIONS[car_idx]
		add_child(word_lbl)
		word_lbl.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.0, 1.0), true)
		_car_word_labels.append(word_lbl)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null, play_once: bool = false) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	target_parent.add_child(sprite_node)
	if sprite_node.load_sheet("TRAIN256", res_id):
		sprite_node.set_palette(3000)
		if (loop_anim or play_once) and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, loop_anim)
		else:
			sprite_node.show_cel(0)
	return sprite_node

func _add_hit_zone(parent_node: Node, pos: Vector2, hit_size: Vector2, handler: Callable) -> Area2D:
	var area = Area2D.new()
	area.position = pos + hit_size * 0.5
	area.input_pickable = true
	parent_node.add_child(area)
	var shape = RectangleShape2D.new()
	shape.size = hit_size
	var col = CollisionShape2D.new()
	col.shape = shape
	area.add_child(col)
	area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handler.call()
		elif event is InputEventScreenTouch and event.pressed:
			handler.call()
	)
	return area

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("train", _skill_level)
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
	_target_chain = _build_target_chain()
	_player_chain = [_target_chain[0]]
	_step_index = 1
	_wrong_strikes = 0
	_is_round_active = true
	_crane_sprite.visible = false
	_active_crate_sprite.visible = false
	_conductor_sprite.load_sheet("TRAIN256", 3210)
	_conductor_sprite.set_palette(3000)
	_conductor_sprite.show_cel(0)
	_train_sprite.load_sheet("TRAIN256", 3036)
	_train_sprite.set_palette(3000)
	_train_sprite.position = Vector2.ZERO
	_train_sprite.play_track(0, false)
	_train_sprite.stop()
	_refresh_chain_display()
	_populate_candidates()
	var start_clip = GameData.get_word_audio_clip(_player_chain[0])
	var cues: Array = ["TRAIN:3000"]
	if not start_clip.is_empty():
		cues.append(start_clip)
	SpeechQueue.stop_audio()
	SpeechQueue.play_sequence(cues, 5)

func _refresh_chain_display():
	for car_idx in range(CHAIN_LENGTH):
		if car_idx < _player_chain.size():
			_car_word_labels[car_idx].set_text(_player_chain[car_idx])
		else:
			_car_word_labels[car_idx].set_text("")

func _populate_candidates():
	for child in _candidates_layer.get_children():
		child.queue_free()
	if _step_index >= _target_chain.size():
		return
	_disabled_crates = [false, false, false]
	_wrong_strikes = 0

	var current_word = _player_chain[_player_chain.size() - 1]
	var winner_word = _target_chain[_step_index]
	var pool4: Array[String] = []
	var pool2: Array[String] = []
	var pool1: Array[String] = []
	var fallback_pool: Array[String] = []

	for word_item in GameData.cvc_words:
		if _player_chain.has(word_item) or word_item == winner_word:
			continue
		var mask_val = GameData.get_word_match_mask(current_word, word_item)
		if mask_val == 4:
			if word_item[1] != current_word[2] and word_item[2] != current_word[1]:
				pool4.append(word_item)
		elif mask_val == 2:
			if word_item[0] != current_word[2] and word_item[2] != current_word[0]:
				pool2.append(word_item)
		elif mask_val == 1:
			if word_item[0] != current_word[1] and word_item[1] != current_word[0]:
				pool1.append(word_item)
		elif not _is_valid_step_mask(mask_val):
			fallback_pool.append(word_item)

	pool4.shuffle()
	pool2.shuffle()
	pool1.shuffle()
	fallback_pool.shuffle()

	var slot_words: Array[String] = [
		pool4[0] if not pool4.is_empty() else (fallback_pool.pop_back() if not fallback_pool.is_empty() else "dog"),
		pool2[0] if not pool2.is_empty() else (fallback_pool.pop_back() if not fallback_pool.is_empty() else "sun"),
		pool1[0] if not pool1.is_empty() else (fallback_pool.pop_back() if not fallback_pool.is_empty() else "pen")
	]

	var win_mask = GameData.get_word_match_mask(current_word, winner_word)
	var replace_candidates: Array[int] = []
	if (win_mask & 4) != 0:
		replace_candidates.append(0)
	if (win_mask & 2) != 0:
		replace_candidates.append(1)
	if (win_mask & 1) != 0:
		replace_candidates.append(2)
	var replace_idx = replace_candidates[randi() % replace_candidates.size()] if not replace_candidates.is_empty() else (randi() % 3)
	slot_words[replace_idx] = winner_word
	slot_words.shuffle()
	_candidate_words = slot_words

	for crate_idx in range(_candidate_words.size()):
		var candidate_word = _candidate_words[crate_idx]
		var crate_pos = CRATE_SLOT_POSITIONS[crate_idx]
		var crate_root = Node2D.new()
		crate_root.position = crate_pos
		_candidates_layer.add_child(crate_root)

		var crate_sprite = _spawn_aseq(IDLE_CRATE_IDS[crate_idx], Vector2.ZERO, false, crate_root)
		var crate_lbl = NFNT_LABEL_SCRIPT.new()
		crate_lbl.position = Vector2(48, 2)
		crate_root.add_child(crate_lbl)
		crate_lbl.setup("RR1_SND", 500, candidate_word, Color(0.0, 0.0, 0.0, 1.0), true)

		var area = _add_hit_zone(crate_root, Vector2.ZERO, Vector2(96, 48), func():
			_on_candidate_pressed(candidate_word, crate_idx)
		)
		area.mouse_entered.connect(func():
			if not _disabled_crates[crate_idx]:
				crate_sprite.modulate = Color(1.0, 0.95, 0.6, 1.0)
				var hover_clip = GameData.get_word_audio_clip(candidate_word)
				if not hover_clip.is_empty():
					SpeechQueue.play_if_idle([hover_clip])
		)
		area.mouse_exited.connect(func():
			crate_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		)

func _on_candidate_pressed(selected_word: String, crate_idx: int = 0):
	if not _is_round_active or _step_index >= _target_chain.size() or _popup_overlay.is_open():
		return
	if crate_idx >= 0 and crate_idx < _disabled_crates.size() and _disabled_crates[crate_idx]:
		return
	var current_word = _player_chain[_player_chain.size() - 1]
	var mask_val = GameData.get_word_match_mask(current_word, selected_word)
	if selected_word == _target_chain[_step_index] or _is_valid_step_mask(mask_val):
		var matrix_row = clampi(_step_index - 1, 0, 2)
		var matrix_col = clampi(crate_idx, 0, 2)
		_crane_sprite.load_sheet("TRAIN256", STEP_CRANE_MATRIX[matrix_row][matrix_col])
		_crane_sprite.set_palette(3000)
		_crane_sprite.position = Vector2(0, -4)
		_crane_sprite.visible = true
		_crane_sprite.play_track(0, false)

		_active_crate_sprite.load_sheet("TRAIN256", STEP_CRATE_MATRIX[matrix_row][matrix_col])
		_active_crate_sprite.set_palette(3000)
		_active_crate_sprite.position = CRATE_SLOT_POSITIONS[matrix_col]
		_active_crate_sprite.visible = true
		_active_crate_sprite.play_track(0, false)

		_player_chain.append(selected_word)
		_step_index += 1
		_wrong_strikes = 0
		_refresh_chain_display()
		var word_clip = GameData.get_word_audio_clip(selected_word)
		if _player_chain.size() >= CHAIN_LENGTH:
			_complete_round(word_clip)
			return
		var cues: Array = ["TRAIN:3000"]
		if not word_clip.is_empty():
			cues.append(word_clip)
		SpeechQueue.stop_audio()
		SpeechQueue.play_sequence(cues, 5)
		_populate_candidates()
	else:
		_wrong_strikes += 1
		if crate_idx >= 0 and crate_idx < _disabled_crates.size():
			_disabled_crates[crate_idx] = true
			if crate_idx < _candidates_layer.get_child_count():
				_candidates_layer.get_child(crate_idx).modulate = Color(0.5, 0.5, 0.5, 0.5)
		_conductor_sprite.load_sheet("TRAIN256", 3230)
		_conductor_sprite.set_palette(3000)
		_conductor_sprite.play_track(0, false)
		if _wrong_strikes >= 2:
			_highlight_correct_crate()

func _highlight_correct_crate():
	var current_word = _player_chain[_player_chain.size() - 1]
	for ii in range(_candidate_words.size()):
		if _disabled_crates[ii]:
			continue
		var mask_val = GameData.get_word_match_mask(current_word, _candidate_words[ii])
		if _candidate_words[ii] == _target_chain[_step_index] or _is_valid_step_mask(mask_val):
			if ii < _candidates_layer.get_child_count():
				_candidates_layer.get_child(ii).modulate = Color(1.0, 1.0, 0.4, 1.0)
			return

func _complete_round(last_clip: String):
	_is_round_active = false
	GameData.record_round_completed("train", 45 * _skill_level)
	_train_sprite.load_sheet("TRAIN256", 3130)
	_train_sprite.set_palette(3000)
	_train_sprite.position = Vector2.ZERO
	_train_sprite.play_track(0, false)
	var cues: Array = ["TRAIN:3000"]
	if not last_clip.is_empty():
		cues.append(last_clip)
	cues.append("TRAIN:3300")
	SpeechQueue.play_sequence(cues, 3)
	await get_tree().create_timer(2.2).timeout
	if is_inside_tree():
		_train_sprite.load_sheet("TRAIN256", 3110)
		_train_sprite.set_palette(3000)
		_train_sprite.position = Vector2.ZERO
		_train_sprite.play_track(0, false)
		await get_tree().create_timer(1.2).timeout
		if is_inside_tree():
			_start_new_train()

func _on_train_custom_command(cmd_id: int, val_x: int, _val_y: int, _flags: int):
	if cmd_id == -3000 and val_x >= 1 and val_x < _player_chain.size():
		var word_clip = GameData.get_word_audio_clip(_player_chain[val_x])
		if not word_clip.is_empty():
			SpeechQueue.play_speech(word_clip, 2)
	elif cmd_id == -3100:
		SpeechQueue.play_sfx("TRAIN:3240", 1)

func _on_crane_custom_command(cmd_id: int, _val_x: int, _val_y: int, _flags: int):
	if cmd_id == -3100:
		SpeechQueue.play_sfx("TRAIN:3203", 1)

func _on_active_crate_custom_command(cmd_id: int, _val_x: int, _val_y: int, _flags: int):
	if cmd_id == -3100:
		SpeechQueue.play_sfx("TRAIN:3213", 1)

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_3:
			var idx = event.keycode - KEY_1
			if idx < _candidate_words.size():
				_on_candidate_pressed(_candidate_words[idx], idx)
		elif event.keycode == KEY_R and not _player_chain.is_empty():
			var clip = GameData.get_word_audio_clip(_player_chain[_player_chain.size() - 1])
			if not clip.is_empty():
				SpeechQueue.play_speech(clip, 2)
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_menu()
