extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const SLOT_POSITIONS = [
	Vector2(9, 141), Vector2(137, 141), Vector2(265, 141), Vector2(393, 141),
	Vector2(9, 269), Vector2(137, 269), Vector2(265, 269), Vector2(393, 269),
	Vector2(137, 13), Vector2(265, 13)
]

const CELEBRATION_IDS = [2040, 2041, 2042]
const CELEBRATION_SOUNDS = [[2051], [2052, 2053, 2054, 2055], [2056, 2057, 2058]]

var _skill_level: int = 1
var _cards: Array[Dictionary] = []
var _slot_nodes: Array[Node2D] = []
var _door_sprites: Array[Node2D] = []
var _face_sprites: Array[Node2D] = []
var _pic_sprites: Array[Node2D] = []
var _word_labels: Array = []
var _selected_indices: Array[int] = []
var _matched_count: int = 0
var _buffered_card_index: int = -1
var _state: int = 0
var _wait_timer: float = 0.0
var _celeb_choice: int = 0

var _popup_overlay: CanvasLayer = null
var _board_layer: Node2D = null
var _mouse_sprite: Node2D = null
var _rabbit_body: Node2D = null
var _rabbit_head: Node2D = null
var _celeb_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("match")
	_build_background()
	_build_stage_actors()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("match")
	_popup_overlay.set_screen_palette(2000)
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round(true)

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("MATCH256", 2000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_mouse_sprite = _spawn_aseq("MATCH256", 2005, Vector2(403, 20), false)
	var mat_area = Area2D.new()
	mat_area.position = Vector2(403, 20) + Vector2(40, 48)
	mat_area.input_pickable = true
	add_child(mat_area)
	var mat_shape = RectangleShape2D.new()
	mat_shape.size = Vector2(80, 96)
	var mat_col = CollisionShape2D.new()
	mat_col.shape = mat_shape
	mat_area.add_child(mat_col)
	mat_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_popup_overlay.open_menu()
		elif event is InputEventScreenTouch and event.pressed:
			_popup_overlay.open_menu()
	)

	_rabbit_body = _spawn_aseq("MATCH256", 2035, Vector2(31, 66), false)
	_rabbit_head = _spawn_aseq("MATCH256", 2032, Vector2(48, 1), false)
	_celeb_sprite = _spawn_aseq("MATCH256", 2040, Vector2.ZERO, false)
	_celeb_sprite.visible = false
	_celeb_sprite.z_index = 10
	_celeb_sprite.custom_command.connect(_on_celeb_custom_command)
	_board_layer = Node2D.new()
	add_child(_board_layer)

func _spawn_aseq(source_name: String, res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet(source_name, res_id):
		sprite_node.set_palette(2000)
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
	return sprite_node

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 6)
	GameData.set_skill_level("match", _skill_level)
	_start_new_round(true)

func _set_rabbit_talking(is_talking: bool):
	if _rabbit_head == null:
		return
	if is_talking and _rabbit_head.get_track_count() > 0:
		_rabbit_head.play_track(0, true)
	else:
		_rabbit_head.stop()
		_rabbit_head.show_cel(0)

func _start_new_round(play_intro: bool = false):
	_selected_indices.clear()
	_matched_count = 0
	_buffered_card_index = -1
	_wait_timer = 0.0
	_celeb_sprite.visible = false
	_celeb_sprite.stop()
	_rabbit_body.visible = true
	_rabbit_head.visible = true
	_set_rabbit_talking(false)
	_mouse_sprite.load_sheet("MATCH256", 2005)
	_mouse_sprite.set_palette(2000)
	_mouse_sprite.show_cel(0)
	_mouse_sprite.visible = true
	_cards = _generate_card_pairs()
	_rebuild_board()
	if play_intro:
		_state = 0
		SpeechQueue.play_speech("MATCH:" + str(2000 + _skill_level - 1), 2)
		_set_rabbit_talking(SpeechQueue.is_playing())
	else:
		_state = 1

func _generate_card_pairs() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	var groups = GameData.get_word_picture_groups()
	var chosen_entries: Array = []
	if not groups.is_empty():
		var group_pool: Array = groups[randi() % groups.size()].duplicate()
		group_pool.shuffle()
		chosen_entries = group_pool.slice(0, mini(5, group_pool.size()))
	if chosen_entries.size() < 5:
		for group_list in groups:
			for entry in group_list:
				if chosen_entries.size() >= 5:
					break
				if not chosen_entries.has(entry):
					chosen_entries.append(entry)

	var lvl_zero = _skill_level - 1
	for pair_idx in range(chosen_entries.size()):
		var entry: Dictionary = chosen_entries[pair_idx]
		var word_val = str(entry.get("word", "cat")).to_lower()
		var pic_id = int(entry.get("pic_id", 7000))
		var sfx_id = int(entry.get("base_sfx_id", 7100))
		var pic_audio = "RR1_SND:" + str(pic_id)

		if lvl_zero == 0:
			deck.append({"card_type": 1, "word": word_val, "label": "", "pic_id": pic_id, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
			deck.append({"card_type": 1, "word": word_val, "label": "", "pic_id": pic_id, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
		elif lvl_zero == 1:
			deck.append({"card_type": 1, "word": word_val, "label": "", "pic_id": pic_id, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
			deck.append({"card_type": 2, "word": word_val, "label": word_val, "pic_id": 0, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
		elif lvl_zero == 2:
			deck.append({"card_type": 2, "word": word_val, "label": word_val, "pic_id": 0, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
			deck.append({"card_type": 2, "word": word_val, "label": word_val, "pic_id": 0, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
		else:
			var char_idx = 0 if lvl_zero == 3 else (2 if lvl_zero == 4 else 1)
			var letter_ch = word_val[char_idx]
			var letter_audio = GameData.get_slot_letter_clip(letter_ch)
			deck.append({"card_type": 1, "word": word_val, "label": "", "pic_id": pic_id, "sfx_id": sfx_id, "audio_key": pic_audio, "revealed": false, "matched": false})
			deck.append({"card_type": 2, "word": word_val, "label": letter_ch, "pic_id": 0, "sfx_id": sfx_id, "audio_key": letter_audio, "revealed": false, "matched": false})

	deck.shuffle()
	return deck

func _cards_match(card_a: Dictionary, card_b: Dictionary) -> bool:
	var lvl_zero = _skill_level - 1
	var word_a = str(card_a.get("word", ""))
	var word_b = str(card_b.get("word", ""))
	var type_a = int(card_a.get("card_type", 1))
	var type_b = int(card_b.get("card_type", 1))
	if lvl_zero <= 2:
		return word_a == word_b
	var char_idx = 0 if lvl_zero == 3 else (2 if lvl_zero == 4 else 1)
	return type_a != type_b and word_a[char_idx] == word_b[char_idx]

func _rebuild_board():
	for child in _board_layer.get_children():
		child.queue_free()
	_slot_nodes.clear()
	_door_sprites.clear()
	_face_sprites.clear()
	_pic_sprites.clear()
	_word_labels.clear()

	for card_index in range(mini(_cards.size(), SLOT_POSITIONS.size())):
		var slot_pos = SLOT_POSITIONS[card_index]
		var slot_root = Node2D.new()
		slot_root.position = slot_pos
		_board_layer.add_child(slot_root)

		var face_sprite = _spawn_aseq("MATCH256", 2001, Vector2(5, 5), false, slot_root)
		face_sprite.visible = false

		var pic_sprite = ASEQ_SPRITE_SCENE.instantiate()
		pic_sprite.position = Vector2(5, 5)
		pic_sprite.visible = false
		slot_root.add_child(pic_sprite)

		var word_lbl = NFNT_LABEL_SCRIPT.new()
		word_lbl.position = Vector2(54, 42)
		word_lbl.visible = false
		slot_root.add_child(word_lbl)
		word_lbl.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.0, 1.0), true)

		var door_sprite = _spawn_aseq("MATCH256", 2000, Vector2.ZERO, false, slot_root)
		door_sprite.show_cel(0)

		var hit_area = Area2D.new()
		hit_area.position = Vector2(54, 54)
		hit_area.input_pickable = true
		slot_root.add_child(hit_area)
		var shape = RectangleShape2D.new()
		shape.size = Vector2(106, 106)
		var col = CollisionShape2D.new()
		col.shape = shape
		hit_area.add_child(col)
		hit_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_on_card_pressed(card_index)
			elif event is InputEventScreenTouch and event.pressed:
				_on_card_pressed(card_index)
		)

		_slot_nodes.append(slot_root)
		_door_sprites.append(door_sprite)
		_face_sprites.append(face_sprite)
		_pic_sprites.append(pic_sprite)
		_word_labels.append(word_lbl)

func _on_card_pressed(card_index: int):
	if _popup_overlay.is_open():
		return
	var card = _cards[card_index]
	if bool(card["matched"]) or bool(card["revealed"]):
		return
	if _state == 9 or _state == 10 or _state == 11:
		_buffered_card_index = card_index
		return
	if _state != 1 and _state != 5:
		return
	_start_open_card(card_index)

func _start_open_card(card_index: int):
	var card = _cards[card_index]
	card["revealed"] = true
	_selected_indices.append(card_index)
	var door_sprite = _door_sprites[card_index]
	door_sprite.visible = true
	door_sprite.play_track(0, false)
	_state = 2 if _selected_indices.size() == 1 else 6

func _reveal_card_face(card_index: int):
	var card = _cards[card_index]
	_door_sprites[card_index].visible = false
	_face_sprites[card_index].visible = true
	var pic_id = int(card.get("pic_id", 0))
	if pic_id > 0:
		if _pic_sprites[card_index].load_sheet("RR1_256", pic_id):
			_pic_sprites[card_index].set_palette(2000)
			_pic_sprites[card_index].show_cel(0)
			_pic_sprites[card_index].visible = true
			_word_labels[card_index].visible = false
	else:
		_pic_sprites[card_index].visible = false
		_word_labels[card_index].set_text(str(card.get("label", "")))
		_word_labels[card_index].visible = true
	var audio_clip = str(card.get("audio_key", ""))
	if not audio_clip.is_empty():
		SpeechQueue.play_speech(audio_clip, 2)
		_set_rabbit_talking(SpeechQueue.is_playing())

func _hide_card_face(card_index: int):
	_face_sprites[card_index].visible = false
	_pic_sprites[card_index].visible = false
	_word_labels[card_index].visible = false
	_door_sprites[card_index].visible = true
	_door_sprites[card_index].show_cel(0)

func _remove_matched_card(card_index: int):
	_face_sprites[card_index].visible = false
	_pic_sprites[card_index].visible = false
	_word_labels[card_index].visible = false
	_door_sprites[card_index].visible = false

func _process(delta: float):
	match _state:
		0:
			if not SpeechQueue.is_playing():
				_set_rabbit_talking(false)
				_state = 1
		2, 6:
			var card_idx = _selected_indices[_selected_indices.size() - 1]
			if _door_sprites[card_idx].get_play_state() == 5 or _door_sprites[card_idx].get_play_state() == 0:
				_reveal_card_face(card_idx)
				_state = 3 if _state == 2 else 7
		3, 7:
			if not SpeechQueue.is_playing():
				_set_rabbit_talking(false)
				if _state == 3:
					_state = 5
				else:
					_evaluate_pair()
		9:
			var first_idx = _selected_indices[0]
			var second_idx = _selected_indices[1]
			var anim_done = (_pic_sprites[first_idx].get_play_state() != 3 and _pic_sprites[second_idx].get_play_state() != 3 and not SpeechQueue.is_playing())
			if anim_done or _buffered_card_index >= 0:
				_finish_match_pair()
		10:
			_wait_timer -= delta
			if _wait_timer <= 0.0 or _buffered_card_index >= 0:
				_finish_mismatch_pair()
		12:
			if not SpeechQueue.is_playing():
				_set_rabbit_talking(false)
				_start_celebration_anim()
		13:
			if _celeb_sprite.get_play_state() == 5 or _celeb_sprite.get_play_state() == 0:
				_start_new_round(false)

func _evaluate_pair():
	var first_idx = _selected_indices[0]
	var second_idx = _selected_indices[1]
	var first_card = _cards[first_idx]
	var second_card = _cards[second_idx]
	if _cards_match(first_card, second_card):
		first_card["matched"] = true
		second_card["matched"] = true
		_matched_count += 1
		if int(first_card.get("pic_id", 0)) > 0 and _pic_sprites[first_idx].get_track_count() > 0:
			_pic_sprites[first_idx].play_track(0, false)
		if int(second_card.get("pic_id", 0)) > 0 and _pic_sprites[second_idx].get_track_count() > 0:
			_pic_sprites[second_idx].play_track(0, false)
		var sfx_id = int(first_card.get("sfx_id", 0))
		if sfx_id > 0:
			SpeechQueue.play_sfx("RR1_SND:" + str(sfx_id), 2)
		_state = 9
	else:
		_wait_timer = 0.8
		_state = 10

func _finish_match_pair():
	var first_idx = _selected_indices[0]
	var second_idx = _selected_indices[1]
	_remove_matched_card(first_idx)
	_remove_matched_card(second_idx)
	_selected_indices.clear()
	if _matched_count * 2 >= _cards.size():
		_buffered_card_index = -1
		_begin_round_celebration()
		return
	_state = 1
	if _buffered_card_index >= 0:
		var next_idx = _buffered_card_index
		_buffered_card_index = -1
		if not bool(_cards[next_idx]["matched"]) and not bool(_cards[next_idx]["revealed"]):
			_start_open_card(next_idx)

func _finish_mismatch_pair():
	var first_idx = _selected_indices[0]
	var second_idx = _selected_indices[1]
	_cards[first_idx]["revealed"] = false
	_cards[second_idx]["revealed"] = false
	_hide_card_face(first_idx)
	_hide_card_face(second_idx)
	_selected_indices.clear()
	_state = 1
	if _buffered_card_index >= 0:
		var next_idx = _buffered_card_index
		_buffered_card_index = -1
		if not bool(_cards[next_idx]["matched"]) and not bool(_cards[next_idx]["revealed"]):
			_start_open_card(next_idx)

func _begin_round_celebration():
	GameData.record_round_completed("match", 90 * _skill_level)
	_state = 12
	var praise_id = 2030 + (randi() % 5)
	SpeechQueue.play_speech("MATCH:" + str(praise_id), 3)
	_set_rabbit_talking(SpeechQueue.is_playing())

func _start_celebration_anim():
	_celeb_choice = randi() % CELEBRATION_IDS.size()
	var celeb_id = CELEBRATION_IDS[_celeb_choice]
	_rabbit_body.visible = false
	_rabbit_head.visible = false
	if _celeb_choice == 2:
		_mouse_sprite.visible = false
	_celeb_sprite.load_sheet("MATCH256", celeb_id)
	_celeb_sprite.set_palette(2000)
	_celeb_sprite.position = Vector2.ZERO
	_celeb_sprite.visible = true
	_celeb_sprite.play_track(0, false)
	_state = 13

func _on_celeb_custom_command(_cmd_id: int, val_x: int, _val_y: int, _flags: int):
	var sound_list: Array = CELEBRATION_SOUNDS[_celeb_choice]
	if sound_list.is_empty():
		return
	var idx = clampi(val_x, 0, sound_list.size() - 1)
	SpeechQueue.play_sfx("MATCH:" + str(sound_list[idx]), 2)

func _trigger_f1_hint():
	if _state != 1 and _state != 5:
		return
	SpeechQueue.play_speech("MATCH:" + str(2010 + _skill_level - 1), 2)
	for ii in range(_cards.size()):
		if bool(_cards[ii]["matched"]) or bool(_cards[ii]["revealed"]):
			continue
		for jj in range(ii + 1, _cards.size()):
			if bool(_cards[jj]["matched"]) or bool(_cards[jj]["revealed"]):
				continue
			if _cards_match(_cards[ii], _cards[jj]):
				_on_card_pressed(ii)
				return

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_trigger_f1_hint()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_menu()
