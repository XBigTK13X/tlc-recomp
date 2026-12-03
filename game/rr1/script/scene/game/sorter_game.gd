extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const ROUND_TARGET_KEEP = 5

const CRATE_SPRITE_IDS = [4060, 4080, 4100, 4120]
const LETTER_STRIP_IDS = [4250, 4251, 4252]
const RABBIT_REACT_IDS = [4020, 4210, 4220, 4230]

var _active_slot_index: int = 0
var _target_letter: String = "b"
var _pattern: String = "b__"
var _skill_level: int = 1
var _current_word: String = ""
var _current_is_winner: bool = true
var _score: int = 0
var _rounds_done: int = 0
var _crate_x: float = 40.0
var _crate_speed: float = 28.0
var _is_round_active: bool = true
var _used_words: Dictionary = {}
var _keep_tray: Array[String] = []
var _trash_tray: Array[String] = []

var _popup_overlay: CanvasLayer = null
var _rule_label: Label = null
var _score_label: Label = null
var _level_btn: Button = null
var _crate_node: Node2D = null
var _crate_sprite: Node2D = null
var _word_label: Label = null
var _keep_tray_label: Label = null
var _trash_tray_label: Label = null
var _feedback_label: Label = null
var _mascot_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _trash_anim_sprite: Node2D = null
var _go_sprite: Node2D = null
var _strip_sprite: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("sorter")
	_rounds_done = GameData.get_completed_rounds("sorter")
	_build_background()
	_build_stage_sprites()
	_build_ui()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("sorter")
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("SORT256", 4000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_sprites():
	_spawn_aseq(4160, Vector2(236, 18), false)
	_spawn_aseq(4090, Vector2(18, 168), true)
	_spawn_aseq(4110, Vector2(210, 168), false)
	_spawn_aseq(4240, Vector2(396, 182), true)
	_spawn_aseq(4140, Vector2(220, 200), false)

	_strip_sprite = _spawn_aseq(LETTER_STRIP_IDS[0], Vector2(12, 26), false)

	_mascot_sprite = _spawn_aseq(4010, Vector2(360, 184), true)
	_mouse_sprite = _spawn_aseq(4180, Vector2(16, 232), true)
	var pointer_sprite = _spawn_aseq(4070, Vector2(142, 316), false)
	pointer_sprite.visible = false

	_trash_anim_sprite = _spawn_aseq(4130, Vector2(218, 160), false)
	_trash_anim_sprite.visible = false
	_trash_anim_sprite.track_finished.connect(func(_idx: int): _trash_anim_sprite.visible = false)

	_go_sprite = _spawn_aseq(4170, Vector2(448, 30), false)
	var go_area = Area2D.new()
	go_area.position = Vector2(471, 49)
	go_area.input_pickable = true
	add_child(go_area)
	var go_shape = RectangleShape2D.new()
	go_shape.size = Vector2(48, 40)
	var go_col = CollisionShape2D.new()
	go_col.shape = go_shape
	go_area.add_child(go_col)
	go_area.mouse_entered.connect(func():
		if _go_sprite.get_cel_count() > 1:
			_go_sprite.show_cel(1)
	)
	go_area.mouse_exited.connect(func(): _go_sprite.show_cel(0))
	go_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_speak_current_rule_and_word()
	)

	_crate_node = Node2D.new()
	_crate_node.position = Vector2(40, 114)
	add_child(_crate_node)
	_crate_sprite = _spawn_aseq(4080, Vector2.ZERO, false, _crate_node)
	_word_label = Label.new()
	_word_label.position = Vector2(8, 12)
	_word_label.size = Vector2(92, 32)
	_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_word_label.add_theme_font_size_override("font_size", 22)
	_word_label.add_theme_color_override("font_color", Color(0.15, 0.08, 0.02, 1.0))
	_crate_node.add_child(_word_label)

func _build_ui():
	var ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 2)
	top_bar.size = Vector2(496, 22)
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

	_keep_tray_label = Label.new()
	_keep_tray_label.position = Vector2(382, 76)
	_keep_tray_label.size = Vector2(120, 100)
	_keep_tray_label.add_theme_font_size_override("font_size", 10)
	_keep_tray_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.78, 1.0))
	_keep_tray_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_keep_tray_label)

	_trash_tray_label = Label.new()
	_trash_tray_label.position = Vector2(218, 224)
	_trash_tray_label.size = Vector2(120, 96)
	_trash_tray_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trash_tray_label.add_theme_font_size_override("font_size", 10)
	_trash_tray_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.75, 1.0))
	_trash_tray_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_trash_tray_label)

	_feedback_label = Label.new()
	_feedback_label.position = Vector2(86, 316)
	_feedback_label.size = Vector2(340, 22)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 11)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	ui_layer.add_child(_feedback_label)

	var action_bar = HBoxContainer.new()
	action_bar.position = Vector2(116, 344)
	action_bar.size = Vector2(280, 30)
	action_bar.add_theme_constant_override("separation", 18)
	ui_layer.add_child(action_bar)

	var keep_btn = Button.new()
	keep_btn.text = "Keep (Left)"
	keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep_btn.add_theme_font_size_override("font_size", 10)
	keep_btn.pressed.connect(func(): _submit_choice(true))
	action_bar.add_child(keep_btn)

	var trash_btn = Button.new()
	trash_btn.text = "Trash (Right)"
	trash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trash_btn.add_theme_font_size_override("font_size", 10)
	trash_btn.pressed.connect(func(): _submit_choice(false))
	action_bar.add_child(trash_btn)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("SORT256", res_id):
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
	return sprite_node

func _set_skill_level(level: int):
	_skill_level = clampi(level, 1, 4)
	GameData.set_skill_level("sorter", _skill_level)
	_level_btn.text = "Lvl " + str(_skill_level)
	_start_new_round()

func _start_new_round():
	_used_words.clear()
	_keep_tray.clear()
	_trash_tray.clear()
	_card_speed_update()
	_pick_round_pattern()
	var strip_id = LETTER_STRIP_IDS[mini(_active_slot_index, LETTER_STRIP_IDS.size() - 1)]
	_strip_sprite.load_sheet("SORT256", strip_id)
	_strip_sprite.show_cel(0)
	_refresh_hud()
	_spawn_next_word()

func _card_speed_update():
	_crate_speed = 20.0 + float(_skill_level) * 10.0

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
	for ii in range(mini(mask_string.length(), 26)):
		if mask_string[ii] == "1":
			var candidate_letter = String.chr("a".unicode_at(0) + ii)
			var test_pattern = _build_pattern(chosen_slot, candidate_letter)
			if _count_matching_words(test_pattern) >= ROUND_TARGET_KEEP:
				allowed_letters.append(candidate_letter)
	_target_letter = "a" if allowed_letters.is_empty() else allowed_letters[randi() % allowed_letters.size()]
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
		for ii in range(3):
			if pattern_text[ii] != "_" and lower_word[ii] == pattern_text[ii]:
				return true
		return false
	for ii in range(3):
		if pattern_text[ii] != "_" and lower_word[ii] != pattern_text[ii]:
			return false
	return true

func _refresh_hud():
	var slot_names = ["Starts With", "Middle Vowel", "Ends With"]
	var rule_title = "Any Slot" if _skill_level == 4 else slot_names[_active_slot_index]
	_rule_label.text = "Rule: %s '%s' (%s)" % [rule_title, _target_letter.to_upper(), _pattern.to_upper()]
	_score_label.text = "Score: %d | Rnd: %d" % [_score, _rounds_done]
	var keep_lines: Array[String] = ["KEEP (%d/%d):" % [_keep_tray.size(), ROUND_TARGET_KEEP]]
	for word_item in _keep_tray:
		keep_lines.append("  " + word_item.to_upper())
	_keep_tray_label.text = "\n".join(keep_lines)
	var trash_lines: Array[String] = ["TRASH (%d/5):" % _trash_tray.size()]
	for word_item in _trash_tray:
		trash_lines.append(word_item.to_upper())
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
	var crate_id = CRATE_SPRITE_IDS[randi() % CRATE_SPRITE_IDS.size()]
	_crate_sprite.load_sheet("SORT256", crate_id)
	_crate_sprite.show_cel(0)
	_word_label.text = _current_word.to_upper()
	_crate_x = 36.0
	_crate_node.position = Vector2(_crate_x, 114.0)
	_is_round_active = true
	_speak_current_rule_and_word()

func _speak_current_rule_and_word():
	var cues: Array = []
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if not word_clip.is_empty():
		cues.append(word_clip)
	SpeechQueue.play_sequence(cues)

func _process(delta: float):
	if not _is_round_active or _popup_overlay.is_open():
		return
	_crate_x += _crate_speed * delta
	_crate_node.position.x = _crate_x
	if _crate_x >= 286.0:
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
			_mascot_sprite.load_sheet("SORT256", RABBIT_REACT_IDS[randi() % RABBIT_REACT_IDS.size()])
			_mascot_sprite.play_track(0, false)
			_mouse_sprite.load_sheet("SORT256", 4190)
			_mouse_sprite.play_track(0, false)
		else:
			if _trash_tray.size() < 5:
				_trash_tray.append(_current_word)
			_trash_anim_sprite.visible = true
			_trash_anim_sprite.play_track(0, false)
		_feedback_label.text = "Correct! " + _current_word.to_upper()
		var cues: Array = ["SORT:4000"]
		if not word_clip.is_empty():
			cues.append(word_clip)
		var letter_clip = GameData.get_letter_phonics_clip(_target_letter)
		if not letter_clip.is_empty():
			cues.append(letter_clip)
		SpeechQueue.play_sequence(cues)
		_refresh_hud()
		if _keep_tray.size() >= ROUND_TARGET_KEEP:
			_complete_round()
			return
	else:
		_feedback_label.text = "Oops! %s does %s" % [_current_word.to_upper(), "match" if _current_is_winner else "not match"]
		_mascot_sprite.load_sheet("SORT256", 4131)
		_mascot_sprite.play_track(0, false)
		_popup_overlay.play_wrong_answer_cue()
	_spawn_next_word()

func _complete_round():
	_is_round_active = false
	_rounds_done += 1
	GameData.record_round_completed("sorter", 50 * _skill_level)
	_feedback_label.text = "Round complete! Great sorting!"
	_mascot_sprite.load_sheet("SORT256", 4132)
	_mascot_sprite.play_track(0, false)
	SpeechQueue.play_sequence(["SORT:4000", "SORT:4500"])
	await get_tree().create_timer(1.5).timeout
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
		elif event.keycode == KEY_LEFT:
			_submit_choice(true)
		elif event.keycode == KEY_RIGHT:
			_submit_choice(false)
		elif event.keycode == KEY_R:
			_speak_current_rule_and_word()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_skill_level(event.keycode - KEY_0)
		elif event.keycode == KEY_ESCAPE:
			Scenes.goto(Scenes.STATION_HUB)
