extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const WORDS_PER_ROUND = 3
const TILE_X_POSITIONS = [139, 185, 231, 277, 323, 1, 47, 93, 369, 415, 461]
const SLOT_CHAR_OFFSETS = [0, 32, 56]
const SLOT_CHAR_WIDTHS = [32, 24, 32]
const RABBIT_CAN_X = [151, 151, 151, 244, 244, 13, 13, 13, 381, 381, 381]

static var _first_visit_done: bool = false

var _skill_level: int = 1
var _round_entries: Array = []
var _round_words: Array[String] = []
var _word_slots: Array[Array] = []
var _slot_labels: Array[Array] = []
var _tile_letters: Array[String] = []
var _tile_used: Array[bool] = []
var _tile_nodes: Array[Node2D] = []
var _selected_tile_idx: int = -1
var _focused_word_idx: int = 0
var _focused_char_idx: int = 0
var _is_round_active: bool = true
var _color_idx: int = 0

var _popup_overlay: CanvasLayer = null
var _monitors_layer: Node2D = null
var _tiles_layer: Node2D = null
var _crate_highlight: Node2D = null
var _cursor_sprite: Node2D = null
var _rabbit_sprite: Node2D = null
var _brush_sprite: Node2D = null
var _splash_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _dog_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("label")
	_build_background()
	_build_stage_actors()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("label")
	_popup_overlay.set_screen_palette(5000)
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round()
	if not _first_visit_done:
		_first_visit_done = true
		var intro_sprite = _spawn_aseq(5001, Vector2.ZERO, false, null, true)
		intro_sprite.sequence_finished.connect(func(_tr: int): intro_sprite.queue_free())
		SpeechQueue.stop_audio()
		SpeechQueue.play_speech("LABEL:5054", 5)

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("LABEL256", 5000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_actors():
	_monitors_layer = Node2D.new()
	add_child(_monitors_layer)
	_tiles_layer = Node2D.new()
	add_child(_tiles_layer)

	_crate_highlight = _spawn_aseq(5002, Vector2.ZERO, false)
	_crate_highlight.visible = false
	_cursor_sprite = _spawn_aseq(5004, Vector2(29, 174), false)
	_cursor_sprite.visible = false

	_rabbit_sprite = _spawn_aseq(5006, Vector2(151, 205), false)
	_brush_sprite = _spawn_aseq(5013, Vector2(158, 281), false)
	_brush_sprite.visible = false
	_splash_sprite = _spawn_aseq(5017, Vector2(120, 170), false)
	_splash_sprite.visible = false

	_mouse_sprite = _spawn_aseq(5036, Vector2.ZERO, false, null, true)
	_add_hit_zone(self, Vector2(429, 42), Vector2(72, 102), func(): _popup_overlay.open_menu())

	_dog_sprite = _spawn_aseq(5027, Vector2(385, 220), true)
	_add_hit_zone(self, Vector2(385, 220), Vector2(63, 49), func(): SpeechQueue.play_sfx("LABEL:5062", 2))

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null, play_once: bool = false) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	target_parent.add_child(sprite_node)
	if sprite_node.load_sheet("LABEL256", res_id):
		sprite_node.set_palette(5000)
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
	GameData.set_skill_level("label", _skill_level)
	_start_new_round()

func _start_new_round():
	_selected_tile_idx = -1
	_is_round_active = true
	_color_idx = randi() & 3
	_cursor_sprite.visible = false
	_crate_highlight.visible = false
	_pick_round_entries()
	_build_word_panels()
	_build_letter_tiles()
	_focus_first_blank_slot()

func _pick_round_entries():
	_round_entries.clear()
	_round_words.clear()
	var groups = GameData.get_word_picture_groups()
	if not groups.is_empty():
		var group_pool: Array = groups[randi() % groups.size()].duplicate()
		group_pool.shuffle()
		_round_entries = group_pool.slice(0, mini(WORDS_PER_ROUND, group_pool.size()))
	if _round_entries.size() < WORDS_PER_ROUND:
		for group_list in groups:
			for entry in group_list:
				if _round_entries.size() >= WORDS_PER_ROUND:
					break
				if not _round_entries.has(entry):
					_round_entries.append(entry)
	for entry in _round_entries:
		_round_words.append(str(entry.get("word", "cat")).to_lower())

func _build_word_panels():
	for child in _monitors_layer.get_children():
		child.queue_free()
	_word_slots.clear()
	_slot_labels.clear()

	_spawn_aseq(5000, Vector2.ZERO, false, _monitors_layer, true)

	for word_idx in range(_round_entries.size()):
		var entry: Dictionary = _round_entries[word_idx]
		var target_word = _round_words[word_idx]
		var pic_id = int(entry.get("pic_id", 7000))

		var pic_sprite = ASEQ_SPRITE_SCENE.instantiate()
		pic_sprite.position = Vector2(word_idx * 140 + 28, 17)
		_monitors_layer.add_child(pic_sprite)
		if pic_sprite.load_sheet("RR1_256", pic_id):
			pic_sprite.set_palette(5000)
			pic_sprite.show_cel(0)

		_add_hit_zone(_monitors_layer, Vector2(word_idx * 140 + 16, 6), Vector2(120, 138), func():
			SpeechQueue.stop_audio()
			SpeechQueue.play_speech("RR1_SND:" + str(pic_id), 5)
		)

		var slot_chars: Array = []
		var word_lbl_list: Array = []
		for char_idx in range(3):
			var is_blank = _is_slot_blank(char_idx)
			var slot_char = "_" if is_blank else target_word[char_idx]
			slot_chars.append(slot_char)

			var slot_x = word_idx * 140 + 34 + SLOT_CHAR_OFFSETS[char_idx]
			var slot_w = SLOT_CHAR_WIDTHS[char_idx]
			var letter_lbl = NFNT_LABEL_SCRIPT.new()
			letter_lbl.position = Vector2(slot_x + slot_w * 0.5, 170)
			_monitors_layer.add_child(letter_lbl)
			letter_lbl.setup("RR1_SND", 500, "" if is_blank else slot_char, Color(0.0, 0.0, 0.0, 1.0), true)
			word_lbl_list.append(letter_lbl)

			var hit_area = _add_hit_zone(_monitors_layer, Vector2(slot_x, 170), Vector2(slot_w, 47), func(): _on_slot_pressed(word_idx, char_idx))
			hit_area.mouse_entered.connect(func():
				if _word_slots[word_idx][char_idx] == "_":
					_focus_slot(word_idx, char_idx, false)
			)
		_word_slots.append(slot_chars)
		_slot_labels.append(word_lbl_list)

func _is_slot_blank(char_idx: int) -> bool:
	match _skill_level:
		1:
			return char_idx == 0
		2:
			return char_idx == 2
		3:
			return char_idx == 1
		4:
			return true
	return char_idx == 0

func _build_letter_tiles():
	for child in _tiles_layer.get_children():
		child.queue_free()
	_tile_letters.clear()
	_tile_used.clear()
	_tile_nodes.clear()

	var excluded_letters: Dictionary = {}
	for word_val in _round_words:
		for ch_idx in range(word_val.length()):
			excluded_letters[word_val[ch_idx].to_lower()] = true

	for word_idx in range(_round_words.size()):
		var target_word = _round_words[word_idx]
		for char_idx in range(3):
			if _is_slot_blank(char_idx):
				_tile_letters.append(target_word[char_idx])

	var distractors: Array[String] = []
	var safety = 0
	while distractors.size() < 2 and safety < 200:
		safety += 1
		var cand = char(97 + (randi() % 23))
		if not excluded_letters.has(cand) and not distractors.has(cand):
			distractors.append(cand)
	for dist_ch in distractors:
		_tile_letters.append(dist_ch)
	_tile_letters.shuffle()

	var tile_count = mini(_tile_letters.size(), TILE_X_POSITIONS.size())
	_tile_letters = _tile_letters.slice(0, tile_count)

	for tile_idx in range(tile_count):
		_tile_used.append(false)
		var tile_pos = Vector2(TILE_X_POSITIONS[tile_idx], 329)
		var holder = Node2D.new()
		holder.position = tile_pos
		_tiles_layer.add_child(holder)

		var can_sprite = _spawn_aseq(5003, Vector2.ZERO, false, holder)
		can_sprite.show_cel(_color_idx)

		var letter_lbl = NFNT_LABEL_SCRIPT.new()
		letter_lbl.position = Vector2(22, 6)
		holder.add_child(letter_lbl)
		letter_lbl.setup("RR1_SND", 500, _tile_letters[tile_idx], Color(0.0, 0.0, 0.0, 1.0), true)

		_add_hit_zone(holder, Vector2.ZERO, Vector2(44, 52), func(): _on_tile_pressed(tile_idx))
		_tile_nodes.append(holder)

func _focus_first_blank_slot():
	for word_idx in range(_round_words.size()):
		for char_idx in range(3):
			if _word_slots[word_idx][char_idx] == "_":
				_focus_slot(word_idx, char_idx, false)
				return

func _focus_slot(word_idx: int, char_idx: int, play_sound: bool = true):
	_focused_word_idx = word_idx
	_focused_char_idx = char_idx
	_crate_highlight.position = Vector2.ZERO
	_crate_highlight.visible = true
	if _crate_highlight.get_track_count() > word_idx:
		_crate_highlight.play_track(word_idx, false)
	_cursor_sprite.position = Vector2(word_idx * 140 + SLOT_CHAR_OFFSETS[char_idx] + 29, 174)
	_cursor_sprite.visible = true
	if play_sound:
		SpeechQueue.play_sfx("LABEL:5064", 1)

func _on_tile_pressed(tile_idx: int):
	if not _is_round_active or _tile_used[tile_idx]:
		return
	if _selected_tile_idx == tile_idx:
		_selected_tile_idx = -1
		_refresh_tile_styles()
		return
	_selected_tile_idx = tile_idx
	_refresh_tile_styles()

	var rabbit_x = RABBIT_CAN_X[tile_idx]
	_rabbit_sprite.position = Vector2(rabbit_x, 205)
	_brush_sprite.load_sheet("LABEL256", 5013 + _color_idx)
	_brush_sprite.set_palette(5000)
	_brush_sprite.position = Vector2(rabbit_x + 7, 281)
	_brush_sprite.visible = true
	SpeechQueue.stop_audio()
	var phonics = GameData.get_letter_phonics_clip(_tile_letters[tile_idx])
	if not phonics.is_empty():
		SpeechQueue.play_speech(phonics, 5)
	elif tile_idx < 8:
		SpeechQueue.play_sfx("LABEL:5063", 2)

func _refresh_tile_styles():
	for tile_idx in range(_tile_nodes.size()):
		var node = _tile_nodes[tile_idx]
		node.visible = not _tile_used[tile_idx]
		node.position.y = 319.0 if (tile_idx == _selected_tile_idx and not _tile_used[tile_idx]) else 329.0

func _on_slot_pressed(word_idx: int, char_idx: int):
	if not _is_round_active:
		return
	if _word_slots[word_idx][char_idx] != "_":
		return
	_focus_slot(word_idx, char_idx, true)
	if _selected_tile_idx < 0 or _selected_tile_idx >= _tile_letters.size():
		return
	_try_place_letter(word_idx, char_idx, _selected_tile_idx)

func _try_place_letter(word_idx: int, char_idx: int, tile_idx: int):
	var chosen_letter = _tile_letters[tile_idx].to_lower()
	var expected_letter = _round_words[word_idx][char_idx].to_lower()
	if chosen_letter == expected_letter:
		_word_slots[word_idx][char_idx] = chosen_letter
		_tile_used[tile_idx] = true
		_selected_tile_idx = -1
		_slot_labels[word_idx][char_idx].set_text(chosen_letter)
		_refresh_tile_styles()

		_brush_sprite.load_sheet("LABEL256", 5009 + _color_idx)
		_brush_sprite.set_palette(5000)
		_brush_sprite.position = Vector2.ZERO
		_brush_sprite.visible = true
		_brush_sprite.play_track(0, false)

		_splash_sprite.load_sheet("LABEL256", 5017 + _color_idx)
		_splash_sprite.set_palette(5000)
		_splash_sprite.position = Vector2(word_idx * 140 + 34 + SLOT_CHAR_OFFSETS[char_idx], 168)
		_splash_sprite.visible = true
		_splash_sprite.play_track(0, false)

		SpeechQueue.stop_audio()
		if _is_word_complete(word_idx):
			var clip = GameData.get_word_audio_clip(_round_words[word_idx])
			var cues: Array = ["LABEL:5064"]
			if not clip.is_empty():
				cues.append(clip)
			SpeechQueue.play_sequence(cues, 5)
		else:
			SpeechQueue.play_sfx("LABEL:5063", 2)

		if _are_all_words_complete():
			_complete_round()
		else:
			_focus_first_blank_slot()
	else:
		_popup_overlay.play_wrong_answer_cue()

func _is_word_complete(word_idx: int) -> bool:
	for char_idx in range(3):
		if _word_slots[word_idx][char_idx] == "_":
			return false
	return true

func _are_all_words_complete() -> bool:
	for word_idx in range(_round_words.size()):
		if not _is_word_complete(word_idx):
			return false
	return true

func _complete_round():
	_is_round_active = false
	_cursor_sprite.visible = false
	_crate_highlight.visible = false
	GameData.record_round_completed("label", 60 * _skill_level)
	_rabbit_sprite.load_sheet("LABEL256", 5025)
	_rabbit_sprite.set_palette(5000)
	_rabbit_sprite.position = Vector2(151, 170)
	_rabbit_sprite.play_track(0, false)
	SpeechQueue.stop_audio()
	SpeechQueue.play_sequence(["LABEL:5064", "LABEL:5058"], 5)
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree():
		_rabbit_sprite.load_sheet("LABEL256", 5006)
		_rabbit_sprite.set_palette(5000)
		_rabbit_sprite.position = Vector2(151, 205)
		_rabbit_sprite.show_cel(0)
		_start_new_round()

func _place_typed_letter(letter: String):
	if not _is_round_active:
		return
	var lower_letter = letter.to_lower()
	var matching_tile = -1
	for tile_idx in range(_tile_letters.size()):
		if not _tile_used[tile_idx] and _tile_letters[tile_idx].to_lower() == lower_letter:
			matching_tile = tile_idx
			break
	if matching_tile < 0:
		_popup_overlay.play_wrong_answer_cue()
		return
	if _word_slots[_focused_word_idx][_focused_char_idx] == "_" and _round_words[_focused_word_idx][_focused_char_idx].to_lower() == lower_letter:
		_try_place_letter(_focused_word_idx, _focused_char_idx, matching_tile)
		return
	for word_idx in range(_round_words.size()):
		for char_idx in range(3):
			if _word_slots[word_idx][char_idx] == "_" and _round_words[word_idx][char_idx].to_lower() == lower_letter:
				_try_place_letter(word_idx, char_idx, matching_tile)
				return
	_popup_overlay.play_wrong_answer_cue()

func _trigger_f1_hint():
	if not _is_round_active:
		return
	var needed_letter = _round_words[_focused_word_idx][_focused_char_idx].to_lower()
	for tile_idx in range(_tile_letters.size()):
		if not _tile_used[tile_idx] and _tile_letters[tile_idx].to_lower() == needed_letter:
			_on_tile_pressed(tile_idx)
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
		elif event.keycode >= KEY_A and event.keycode <= KEY_Z:
			_place_typed_letter(String.chr(event.keycode))
