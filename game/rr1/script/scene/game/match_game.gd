extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

enum MatchMode {
	PICTURE_TO_PICTURE = 1,
	PICTURE_TO_WORD = 2,
	WORD_TO_WORD = 3,
	RHYMING_PAIRS = 4
}

const SLOT_POSITIONS = [
	Vector2(9, 141), Vector2(137, 141), Vector2(265, 141), Vector2(393, 141),
	Vector2(9, 269), Vector2(137, 269), Vector2(265, 269), Vector2(393, 269),
	Vector2(137, 13), Vector2(265, 13)
]

const CELEBRATION_IDS = [2040, 2041, 2042]
const CELEBRATION_SOUNDS = [[2051], [2052, 2053, 2054, 2055], [2056, 2057, 2058]]

var _skill_level: int = 2
var _cards: Array[Dictionary] = []
var _slot_nodes: Array[Node2D] = []
var _door_sprites: Array[Node2D] = []
var _face_sprites: Array[Node2D] = []
var _pic_sprites: Array[Node2D] = []
var _word_labels: Array[Label] = []
var _selected_indices: Array[int] = []
var _matched_count: int = 0
var _score: int = 0
var _rounds_done: int = 0
var _is_locked: bool = false
var _picture_ids: Array = []

var _popup_overlay: CanvasLayer = null
var _mode_button: Button = null
var _score_label: Label = null
var _status_label: Label = null
var _board_layer: Node2D = null
var _mouse_sprite: Node2D = null
var _rabbit_body: Node2D = null
var _rabbit_head: Node2D = null
var _celeb_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("match")
	_rounds_done = GameData.get_completed_rounds("match")
	_picture_ids = GameData.get_picture_sprite_ids()
	_build_background()
	_build_stage_actors()
	_build_ui()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("match")
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round()
	SpeechQueue.play_sequence(["MATCH:" + str(2010 + _skill_level - 1)])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("MATCH256", 2000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_mouse_sprite = _spawn_aseq(2005, Vector2(403, 20), false)
	_rabbit_body = _spawn_aseq(2035, Vector2(31, 66), false)
	_rabbit_head = _spawn_aseq(2032, Vector2(48, 1), true)
	_celeb_sprite = _spawn_aseq(2040, Vector2(31, 1), false)
	_celeb_sprite.visible = false
	_celeb_sprite.z_index = 10
	_board_layer = Node2D.new()
	add_child(_board_layer)

func _build_ui():
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 2)
	top_bar.size = Vector2(496, 20)
	top_bar.add_theme_constant_override("separation", 4)
	ui_layer.add_child(top_bar)

	_status_label = Label.new()
	_status_label.text = "Matchup"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_status_label)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 10)
	_score_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top_bar.add_child(_score_label)

	_mode_button = Button.new()
	_mode_button.add_theme_font_size_override("font_size", 9)
	_mode_button.pressed.connect(_cycle_mode)
	top_bar.add_child(_mode_button)

	var reset_btn = Button.new()
	reset_btn.text = "New"
	reset_btn.add_theme_font_size_override("font_size", 9)
	reset_btn.pressed.connect(_start_new_round)
	top_bar.add_child(reset_btn)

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

	_update_mode_button_text()

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("MATCH256", res_id):
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
	return sprite_node

func _update_mode_button_text():
	var mode_names = ["", "Lvl 1: Pic-Pic", "Lvl 2: Pic-Word", "Lvl 3: Word-Word", "Lvl 4: Rhymes"]
	_mode_button.text = mode_names[_skill_level]

func _cycle_mode():
	_set_skill_level((_skill_level % 4) + 1)

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("match", _skill_level)
	_update_mode_button_text()
	SpeechQueue.play_sequence(["MATCH:" + str(2000 + _skill_level - 1)])
	_start_new_round()

func _start_new_round():
	_selected_indices.clear()
	_matched_count = 0
	_is_locked = false
	_celeb_sprite.visible = false
	_celeb_sprite.stop()
	_rabbit_body.visible = true
	_rabbit_head.visible = true
	_mouse_sprite.load_sheet("MATCH256", 2005)
	_mouse_sprite.show_cel(0)
	_mouse_sprite.visible = true
	_cards = _generate_card_pairs()
	_rebuild_board()
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_status_label.text = "Find all 5 matching pairs"

func _generate_card_pairs() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	if _skill_level == MatchMode.RHYMING_PAIRS:
		var rhyme_groups = _find_rhyme_pairs(5)
		for pair_idx in range(rhyme_groups.size()):
			var pair_words: Array = rhyme_groups[pair_idx]
			var word_a = str(pair_words[0])
			var word_b = str(pair_words[1])
			deck.append({"pair_id": pair_idx, "label": word_a.to_upper(), "word": word_a, "pic_id": 0, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": word_b.to_upper(), "word": word_b, "pic_id": 0, "revealed": false, "matched": false})
	elif _skill_level == MatchMode.PICTURE_TO_PICTURE:
		var chosen_pics = _pick_unique_pictures(5)
		for pair_idx in range(chosen_pics.size()):
			var pic_id = int(chosen_pics[pair_idx])
			var audio_key = GameData.get_picture_audio_clip(pic_id)
			deck.append({"pair_id": pair_idx, "label": "", "word": "", "audio_key": audio_key, "pic_id": pic_id, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": "", "word": "", "audio_key": audio_key, "pic_id": pic_id, "revealed": false, "matched": false})
	elif _skill_level == MatchMode.PICTURE_TO_WORD:
		var chosen_words = _pick_unique_words(5)
		var shuffled_pics = _pick_unique_pictures(5)
		for pair_idx in range(chosen_words.size()):
			var word_val = chosen_words[pair_idx]
			var pic_id = int(shuffled_pics[pair_idx]) if pair_idx < shuffled_pics.size() else 0
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": pic_id, "revealed": false, "matched": false})
			deck.append({"pair_id": pair_idx, "label": word_val.to_upper(), "word": word_val, "pic_id": 0, "revealed": false, "matched": false})
	else:
		var chosen_words = _pick_unique_words(5)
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
		return ["cat", "bat", "dog", "sun", "hat"]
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

		var face_sprite = _spawn_aseq(2001, Vector2(5, 5), false, slot_root)
		face_sprite.visible = false

		var pic_sprite = ASEQ_SPRITE_SCENE.instantiate()
		pic_sprite.position = Vector2(5, 5)
		pic_sprite.visible = false
		slot_root.add_child(pic_sprite)

		var word_lbl = Label.new()
		word_lbl.position = Vector2(5, 5)
		word_lbl.size = Vector2(98, 98)
		word_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word_lbl.add_theme_font_size_override("font_size", 24)
		word_lbl.add_theme_color_override("font_color", Color(0.12, 0.08, 0.04, 1.0))
		word_lbl.visible = false
		slot_root.add_child(word_lbl)

		var door_sprite = _spawn_aseq(2000, Vector2.ZERO, false, slot_root)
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
	if _is_locked or _popup_overlay.is_open():
		return
	var card = _cards[card_index]
	if bool(card["matched"]) or bool(card["revealed"]):
		return
	card["revealed"] = true
	SpeechQueue.play_sfx("MATCH:2050")
	_reveal_card(card_index, card)

	var audio_clip = str(card.get("audio_key", ""))
	if audio_clip.is_empty():
		audio_clip = GameData.get_word_audio_clip(str(card.get("word", "")))
	if not audio_clip.is_empty():
		SpeechQueue.play_sequence([audio_clip])
	_selected_indices.append(card_index)
	if _selected_indices.size() == 2:
		_evaluate_pair()

func _reveal_card(card_index: int, card: Dictionary):
	var door_sprite = _door_sprites[card_index]
	door_sprite.play_track(0, false)
	door_sprite.visible = false
	_face_sprites[card_index].visible = true
	var pic_id = int(card.get("pic_id", 0))
	if pic_id > 0:
		if _pic_sprites[card_index].load_sheet("RR1_256", pic_id):
			_pic_sprites[card_index].show_cel(0)
			_pic_sprites[card_index].visible = true
			_word_labels[card_index].visible = false
			return
	_pic_sprites[card_index].visible = false
	_word_labels[card_index].text = str(card.get("label", ""))
	_word_labels[card_index].visible = true

func _hide_card(card_index: int):
	_face_sprites[card_index].visible = false
	_pic_sprites[card_index].visible = false
	_word_labels[card_index].visible = false
	_door_sprites[card_index].visible = true
	_door_sprites[card_index].show_cel(0)

func _evaluate_pair():
	_is_locked = true
	var first_idx = _selected_indices[0]
	var second_idx = _selected_indices[1]
	var first_card = _cards[first_idx]
	var second_card = _cards[second_idx]
	if int(first_card["pair_id"]) == int(second_card["pair_id"]):
		first_card["matched"] = true
		second_card["matched"] = true
		_matched_count += 1
		_score += 15 * _skill_level
		_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
		_status_label.text = "Matched! Pairs: %d/5" % _matched_count
		_rabbit_head.play_track(1 % maxi(_rabbit_head.get_track_count(), 1), false)
		_mouse_sprite.load_sheet("MATCH256", 2010)
		_mouse_sprite.play_track(0, false)
		SpeechQueue.play_sequence(["MATCH:2000"])
		_selected_indices.clear()
		_is_locked = false
		if _matched_count * 2 >= _cards.size():
			_complete_round()
	else:
		_status_label.text = "Not a match, try again"
		_popup_overlay.play_wrong_answer_cue()
		await get_tree().create_timer(0.8).timeout
		if not is_inside_tree():
			return
		first_card["revealed"] = false
		second_card["revealed"] = false
		_hide_card(first_idx)
		_hide_card(second_idx)
		_selected_indices.clear()
		_is_locked = false

func _complete_round():
	_is_locked = true
	_rounds_done += 1
	GameData.record_round_completed("match", 90 * _skill_level)
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	_status_label.text = "All pairs matched! Great job!"

	var celeb_choice = randi() % CELEBRATION_IDS.size()
	var celeb_id = CELEBRATION_IDS[celeb_choice]
	_rabbit_body.visible = false
	_rabbit_head.visible = false
	if celeb_choice == 2:
		_mouse_sprite.visible = false
	_celeb_sprite.load_sheet("MATCH256", celeb_id)
	_celeb_sprite.visible = true
	_celeb_sprite.play_track(0, false)

	var praise_id = 2030 + (randi() % 5)
	var cues: Array = ["MATCH:" + str(praise_id)]
	for sfx_id in CELEBRATION_SOUNDS[celeb_choice]:
		cues.append("MATCH:" + str(sfx_id))
	SpeechQueue.play_sequence(cues)

	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		_start_new_round()

func _unhandled_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
