extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const ROUND_TARGET_TOTAL = 5
const CRATE_SPRITE_IDS = [4080]
const LETTER_STRIP_IDS = [4250, 4251, 4252]
const LETTER_STRIP_CHARS = [
	"bcdfghjlmnprstw",
	"bdgmnptx",
	"aeiou"
]
const SHELF_CRATE_Y = [93, 151, 209, 267, 325]
const CELEBRATION_PRAISE_IDS = [4082, 4084, 4086, 4088, 4091, 4092, 4093, 4094, 4095]

var _active_slot_index: int = 0
var _target_letter: String = "b"
var _pattern: String = "b__"
var _skill_level: int = 1
var _current_word: String = ""
var _current_is_winner: bool = true
var _correct_count: int = 0
var _mistake_count: int = 0
var _crate_x: float = 235.0
var _crate_speed: float = 28.0
var _is_round_active: bool = true
var _is_animating_choice: bool = false
var _in_intro_tutorial: bool = false
var _skip_intro_requested: bool = false
var _chute_open: bool = false
var _strip_open: bool = false
var _used_words: Dictionary = {}
var _keep_tray: Array[Dictionary] = []
var _trash_error_tray: Array[String] = []

var _popup_overlay: CanvasLayer = null
var _shelf_sprite: Node2D = null
var _crate_node: Node2D = null
var _crate_sprite: Node2D = null
var _word_label: Node2D = null
var _pattern_label: Node2D = null
var _shelf_crate_nodes: Array = []
var _shelf_crate_sprites: Array = []
var _shelf_labels: Array = []
var _trash_labels: Array = []
var _mascot_sprite: Node2D = null
var _rabbit_talk_head: Node2D = null
var _rabbit_talk_body: Node2D = null
var _mouse_sprite: Node2D = null
var _mouse_head_sprite: Node2D = null
var _chute_sprite: Node2D = null
var _pusher_sprite: Node2D = null
var _trash_anim_sprite: Node2D = null
var _celeb_sprite: Node2D = null
var _go_sprite: Node2D = null
var _strip_sprite: Node2D = null
var _strip_hit_layer: Node2D = null

func _ready():
	_skill_level = GameData.get_skill_level("sorter")
	_build_background()
	_build_stage_sprites()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("sorter")
	_popup_overlay.set_screen_palette(4000)
	_popup_overlay.level_selected.connect(func(new_level: int): _set_skill_level(new_level))
	_start_new_round()

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("SORT256", 4000)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_stage_sprites():
	var sign_sprite = _spawn_aseq(4160, Vector2.ZERO, false, null, true)
	sign_sprite.stop()
	_add_hit_zone(self, Vector2(238, 19), Vector2(95, 49), _toggle_letter_strip)

	_pattern_label = NFNT_LABEL_SCRIPT.new()
	_pattern_label.position = Vector2(286, 22)
	add_child(_pattern_label)
	_pattern_label.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.85, 1.0), true)

	_shelf_sprite = _spawn_aseq(4090, Vector2.ZERO, false, null, true)
	_shelf_sprite.stop()
	for ii in range(ROUND_TARGET_TOTAL):
		var crate_y = SHELF_CRATE_Y[ii]
		var shelf_node = Node2D.new()
		shelf_node.position = Vector2(391, crate_y)
		shelf_node.visible = false
		add_child(shelf_node)
		var shelf_crate = _spawn_aseq(4100, Vector2.ZERO, false, shelf_node)
		var shelf_lbl = NFNT_LABEL_SCRIPT.new()
		shelf_lbl.position = Vector2(54, 5)
		shelf_node.add_child(shelf_lbl)
		shelf_lbl.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.85, 1.0), true)
		_shelf_crate_nodes.append(shelf_node)
		_shelf_crate_sprites.append(shelf_crate)
		_shelf_labels.append(shelf_lbl)

		var trash_lbl = NFNT_LABEL_SCRIPT.new()
		trash_lbl.position = Vector2(288, 232 + ii * 22)
		add_child(trash_lbl)
		trash_lbl.setup("FONT", 50, "", Color(0.8, 0.0, 0.0, 1.0), true)
		_trash_labels.append(trash_lbl)

	_chute_sprite = _spawn_aseq(4110, Vector2.ZERO, false, null, true)
	_add_hit_zone(self, Vector2(378, 74), Vector2(134, 310), func(): _submit_choice(true))
	_add_hit_zone(self, Vector2(222, 180), Vector2(135, 204), func(): _submit_choice(false))

	_spawn_aseq(4240, Vector2(30, 100), true)

	_mascot_sprite = _spawn_aseq(4010, Vector2(34, 192), true)
	_rabbit_talk_body = _spawn_aseq(4230, Vector2(34, 265), false)
	_rabbit_talk_body.visible = false
	_rabbit_talk_head = _spawn_aseq(4220, Vector2(69, 192), false)
	_rabbit_talk_head.visible = false
	_mouse_sprite = _spawn_aseq(4180, Vector2(373, 22), true)
	_mouse_head_sprite = _spawn_aseq(4190, Vector2(373, 7), false)
	_add_hit_zone(self, Vector2(373, 7), Vector2(117, 74), func(): _popup_overlay.open_menu())

	_pusher_sprite = _spawn_aseq(4070, Vector2.ZERO, false)
	_pusher_sprite.visible = false
	_pusher_sprite.z_index = 3

	_trash_anim_sprite = _spawn_aseq(4120, Vector2(235, 89), false)
	_trash_anim_sprite.visible = false
	_trash_anim_sprite.track_finished.connect(func(_idx: int): _trash_anim_sprite.visible = false)

	_crate_node = Node2D.new()
	_crate_node.position = Vector2(235, 89)
	_crate_node.z_index = 2
	add_child(_crate_node)
	_crate_sprite = _spawn_aseq(4080, Vector2.ZERO, false, _crate_node)
	_crate_sprite.custom_command.connect(_on_crate_custom_command)
	_crate_sprite.event_stepped.connect(_on_crate_event_stepped)
	_word_label = NFNT_LABEL_SCRIPT.new()
	_word_label.position = Vector2(54, 6)
	_crate_node.add_child(_word_label)
	_word_label.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.0, 1.0), true)

	var trash_front = _spawn_aseq(4140, Vector2.ZERO, false, null, true)
	trash_front.z_index = 4
	trash_front.stop()

	_go_sprite = _spawn_aseq(4170, Vector2(93, 21), false)
	var go_area = _add_hit_zone(self, Vector2(93, 21), Vector2(46, 39), _on_go_pressed)
	go_area.mouse_entered.connect(func():
		if _go_sprite.get_cel_count() > 1:
			_go_sprite.show_cel(1)
	)
	go_area.mouse_exited.connect(func(): _go_sprite.show_cel(0))

	_strip_sprite = _spawn_aseq(LETTER_STRIP_IDS[0], Vector2(93, 2), false)
	_strip_sprite.visible = false
	_strip_sprite.z_index = 8
	_strip_sprite.custom_command.connect(_on_strip_custom_command)
	_strip_hit_layer = Node2D.new()
	_strip_hit_layer.z_index = 9
	add_child(_strip_hit_layer)

	_celeb_sprite = _spawn_aseq(4130, Vector2.ZERO, false)
	_celeb_sprite.visible = false
	_celeb_sprite.z_index = 10

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null, play_once: bool = false) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	target_parent.add_child(sprite_node)
	if sprite_node.load_sheet("SORT256", res_id):
		sprite_node.set_palette(4000)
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
	GameData.set_skill_level("sorter", _skill_level)
	_start_new_round()

func _start_new_round():
	_used_words.clear()
	_keep_tray.clear()
	_trash_error_tray.clear()
	_correct_count = 0
	_mistake_count = 0
	_chute_open = false
	_strip_open = false
	_chute_sprite.play_track(0, false)
	_mascot_sprite.load_sheet("SORT256", 4010)
	_mascot_sprite.set_palette(4000)
	_mascot_sprite.play_track(0, true)
	_celeb_sprite.visible = false
	_celeb_sprite.stop()
	_card_speed_update()
	_pick_round_pattern()
	_rebuild_letter_strip()
	_refresh_trays()
	_play_round_intro()

func _get_target_letter_audio_clip(letter_ch: String) -> String:
	var lower_ch = letter_ch.to_lower()
	if lower_ch.length() != 1:
		return ""
	var letter_id = lower_ch.unicode_at(0) + 8403
	var clip_key = "RR1_SND:" + str(letter_id)
	if GameData.has_audio_clip(clip_key):
		return clip_key
	return GameData.get_slot_letter_clip(lower_ch)

func _get_rule_audio_sequence() -> Array:
	var rule_id = 4078 if _active_slot_index == 0 else (4079 if _active_slot_index == 2 else 4080)
	var seq: Array = ["SORT:" + str(rule_id)]
	var letter_clip = _get_target_letter_audio_clip(_target_letter)
	if not letter_clip.is_empty():
		seq.append(letter_clip)
	return seq

func _set_rabbit_talking(is_talking: bool):
	if _mascot_sprite == null:
		return
	_mascot_sprite.visible = not is_talking
	_rabbit_talk_body.visible = is_talking
	_rabbit_talk_head.visible = is_talking
	if is_talking:
		_rabbit_talk_body.show_cel(0)
		_rabbit_talk_head.play_track(0, true)
	else:
		_rabbit_talk_head.stop()

func _set_mouse_talking(is_talking: bool):
	if _mouse_head_sprite == null:
		return
	if is_talking:
		_mouse_head_sprite.play_track(0, true)
	else:
		_mouse_head_sprite.stop()
		_mouse_head_sprite.show_cel(0)

func _play_tutorial_line(speaker: String, clip_key: String):
	if _skip_intro_requested or not is_inside_tree():
		return
	_set_rabbit_talking(speaker == "rabbit")
	_set_mouse_talking(speaker == "mouse")
	SpeechQueue.stop_audio()
	SpeechQueue.play_speech(clip_key, 5)
	if SpeechQueue.is_playing():
		await SpeechQueue.queue_finished

func _play_demo_keep(demo_word: String):
	if _skip_intro_requested or not is_inside_tree():
		return
	_set_rabbit_talking(false)
	_set_mouse_talking(false)
	SpeechQueue.stop_audio()
	SpeechQueue.play_sfx("SORT:4506", 1)
	_pusher_sprite.visible = true
	_pusher_sprite.play_track(0, false)
	_crate_sprite.play_track(0, false)
	await _crate_sprite.paused_at_hold
	if _skip_intro_requested or not is_inside_tree():
		return
	_crate_node.visible = false
	_shelf_crate_nodes[0].position = Vector2(391.0, float(SHELF_CRATE_Y[0]))
	_shelf_crate_nodes[0].visible = true
	_shelf_labels[0].set_color(Color(0.0, 0.0, 0.85, 1.0))
	_shelf_labels[0].set_text(demo_word)
	SpeechQueue.play_sfx("SORT:4508", 1)
	if _shelf_sprite != null and _shelf_sprite.get_track_count() > 0:
		_shelf_sprite.play_track(0, false)
	var shelf_tween = create_tween()
	shelf_tween.tween_property(_shelf_crate_nodes[0], "position:y", float(SHELF_CRATE_Y[1]), 0.7)
	await shelf_tween.finished
	if not is_inside_tree():
		return
	if _shelf_sprite != null:
		_shelf_sprite.play_track(0, false)
		_shelf_sprite.stop()
	if not _skip_intro_requested:
		SpeechQueue.stop_audio()
		SpeechQueue.play_sfx("SORT:4502", 5)
		if SpeechQueue.is_playing():
			await SpeechQueue.queue_finished

func _play_demo_trash():
	if _skip_intro_requested or not is_inside_tree():
		return
	_set_rabbit_talking(false)
	_set_mouse_talking(false)
	SpeechQueue.stop_audio()
	SpeechQueue.play_sfx("SORT:4504", 5)
	_chute_open = true
	_chute_sprite.resume()
	var drop_tween = create_tween()
	drop_tween.tween_property(_crate_node, "position:y", 250.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await drop_tween.finished
	if not is_inside_tree():
		return
	_crate_node.visible = false
	if not _skip_intro_requested and SpeechQueue.is_playing():
		await SpeechQueue.queue_finished
	if not is_inside_tree():
		return
	_chute_open = false
	_chute_sprite.resume()

func _show_demo_crate(demo_word: String):
	_crate_sprite.load_sheet("SORT256", 4080)
	_crate_sprite.set_palette(4000)
	_crate_sprite.show_cel(0)
	_word_label.position = Vector2(54, 6)
	_word_label.set_text(demo_word)
	_crate_node.position = Vector2(235.0, 89.0)
	_crate_node.visible = true

func _play_round_intro():
	_is_round_active = false
	_in_intro_tutorial = true
	_skip_intro_requested = false
	_crate_node.visible = false
	var saved_pattern = _pattern
	if not GameData.has_visited_sorter:
		GameData.has_visited_sorter = true
		await _play_tutorial_line("rabbit", "SORT:4000")
		await _play_tutorial_line("rabbit", "SORT:4003")
		if not _skip_intro_requested and is_inside_tree():
			_pattern_label.set_text("c__")
			_show_demo_crate("cat")
		await _play_tutorial_line("mouse", "SORT:4004")
		await _play_tutorial_line("mouse", "SORT:4005")
		await _play_tutorial_line("rabbit", "SORT:4006")
		await _play_tutorial_line("mouse", "SORT:4007")
		await _play_demo_keep("cat")
		if not _skip_intro_requested and is_inside_tree():
			_show_demo_crate("pat")
		await _play_tutorial_line("rabbit", "SORT:4008")
		await _play_tutorial_line("mouse", "SORT:4009")
		await _play_tutorial_line("mouse", "SORT:4010")
		await _play_demo_trash()
		if not _skip_intro_requested and is_inside_tree():
			_show_demo_crate("can")
		await _play_tutorial_line("rabbit", "SORT:4014")
		if is_inside_tree():
			_crate_node.visible = false
			_shelf_crate_nodes[0].visible = false
			_shelf_labels[0].set_text("")
			_pattern_label.set_text(saved_pattern)
	else:
		var greet_clip = "SORT:4001" if (randi() % 2) == 0 else "SORT:4002"
		await _play_tutorial_line("rabbit", greet_clip)
	if not _skip_intro_requested and is_inside_tree():
		_set_mouse_talking(false)
		_set_rabbit_talking(true)
		SpeechQueue.stop_audio()
		SpeechQueue.play_sequence(_get_rule_audio_sequence(), 5)
		if SpeechQueue.is_playing():
			await SpeechQueue.queue_finished
	if not is_inside_tree():
		return
	_in_intro_tutorial = false
	_set_rabbit_talking(false)
	_set_mouse_talking(false)
	_pattern_label.set_text(saved_pattern)
	_refresh_trays()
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
			if _count_matching_words(test_pattern) >= ROUND_TARGET_TOTAL:
				allowed_letters.append(candidate_letter)
	_target_letter = "a" if allowed_letters.is_empty() else allowed_letters[randi() % allowed_letters.size()]
	_pattern = _build_pattern(chosen_slot, _target_letter)
	_pattern_label.set_text(_pattern)

func _toggle_letter_strip():
	if not _is_round_active or _skill_level == 4:
		return
	_strip_open = not _strip_open
	_rebuild_letter_strip()

func _rebuild_letter_strip():
	for child in _strip_hit_layer.get_children():
		child.queue_free()
	if _skill_level == 4 or not _strip_open:
		_strip_sprite.visible = false
		return
	var strip_idx = 0 if _active_slot_index == 0 else (1 if _active_slot_index == 2 else 2)
	_strip_sprite.visible = true
	_strip_sprite.load_sheet("SORT256", LETTER_STRIP_IDS[strip_idx])
	_strip_sprite.set_palette(4000)
	_strip_sprite.show_cel(0)
	var letters: String = LETTER_STRIP_CHARS[strip_idx]
	var step_x = 20.0
	for ii in range(letters.length()):
		var letter_ch = letters[ii]
		_add_hit_zone(_strip_hit_layer, Vector2(93.0 + float(ii) * step_x, 2.0), Vector2(step_x, 22.0), func():
			_on_strip_letter_clicked(letter_ch)
		)

func _on_strip_letter_clicked(letter_ch: String):
	if not _is_round_active or _skill_level == 4:
		return
	_target_letter = letter_ch
	_pattern = _build_pattern(_active_slot_index, _target_letter)
	_pattern_label.set_text(_pattern)
	_strip_open = false
	_rebuild_letter_strip()
	SpeechQueue.play_sfx("SORT:4520", 1)
	_spawn_next_word()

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
	for ii in range(3):
		if pattern_text[ii] != "_" and lower_word[ii] != pattern_text[ii]:
			return false
	return true

func _refresh_trays():
	for ii in range(ROUND_TARGET_TOTAL):
		if ii < _keep_tray.size():
			var item: Dictionary = _keep_tray[ii]
			var shelf_slot = mini(ii + 1, ROUND_TARGET_TOTAL - 1)
			var color_val = Color(0.0, 0.0, 0.85, 1.0) if bool(item["correct"]) else Color(0.8, 0.0, 0.0, 1.0)
			_shelf_crate_nodes[ii].position = Vector2(391.0, float(SHELF_CRATE_Y[shelf_slot]))
			_shelf_crate_nodes[ii].visible = true
			_shelf_labels[ii].set_color(color_val)
			_shelf_labels[ii].set_text(str(item["word"]))
		else:
			_shelf_crate_nodes[ii].visible = false
			_shelf_labels[ii].set_text("")
		if ii < _trash_error_tray.size():
			_trash_labels[ii].set_text(_trash_error_tray[ii])
		else:
			_trash_labels[ii].set_text("")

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
	_crate_sprite.load_sheet("SORT256", 4080)
	_crate_sprite.set_palette(4000)
	_crate_sprite.show_cel(0)
	_word_label.position = Vector2(54, 6)
	_word_label.set_text(_current_word)
	_crate_x = 235.0
	_crate_node.position = Vector2(_crate_x, 89.0)
	_crate_node.visible = true
	_is_animating_choice = false
	_is_round_active = true
	_speak_current_rule_and_word()

func _on_crate_event_stepped(_event_idx: int, event_data: Dictionary):
	var ev_x = float(event_data.get("x", 0))
	var ev_y = float(event_data.get("y", 0))
	_word_label.position = Vector2(54.0 + ev_x, 6.0 + ev_y)

func _speak_current_rule_and_word():
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if not word_clip.is_empty():
		SpeechQueue.stop_audio()
		SpeechQueue.play_speech(word_clip, 5)

func _on_go_pressed():
	if not _is_round_active or _is_animating_choice:
		return
	_speak_current_rule_and_word()

func _process(_delta: float):
	pass

func _submit_choice(player_kept: bool):
	if not _is_round_active or _is_animating_choice or _popup_overlay.is_open():
		return
	_is_animating_choice = true
	if player_kept:
		SpeechQueue.stop_audio()
		SpeechQueue.play_sfx("SORT:4506", 1)
		_pusher_sprite.visible = true
		_pusher_sprite.play_track(0, false)
		_crate_sprite.play_track(0, false)
		await _crate_sprite.paused_at_hold
		if not is_inside_tree():
			return
		var is_correct = _current_is_winner
		if is_correct:
			_correct_count += 1
			_mascot_sprite.load_sheet("SORT256", 4020)
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)
			_mouse_head_sprite.play_track(0, false)
		else:
			_mistake_count += 1
			_mascot_sprite.load_sheet("SORT256", 4131)
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)
		_crate_node.visible = false
		if _keep_tray.size() < ROUND_TARGET_TOTAL:
			_keep_tray.insert(0, {"word": _current_word, "correct": is_correct})
		for ii in range(_keep_tray.size()):
			var item: Dictionary = _keep_tray[ii]
			var color_val = Color(0.0, 0.0, 0.85, 1.0) if bool(item["correct"]) else Color(0.8, 0.0, 0.0, 1.0)
			_shelf_crate_nodes[ii].position = Vector2(391.0, float(SHELF_CRATE_Y[ii]))
			_shelf_crate_nodes[ii].visible = true
			_shelf_labels[ii].set_color(color_val)
			_shelf_labels[ii].set_text(str(item["word"]))
		SpeechQueue.stop_audio()
		SpeechQueue.play_sfx("SORT:4508", 1)
		if _shelf_sprite != null and _shelf_sprite.get_track_count() > 0:
			_shelf_sprite.play_track(0, false)
		var shelf_tween = create_tween().set_parallel(true)
		for ii in range(_keep_tray.size()):
			var next_slot = mini(ii + 1, ROUND_TARGET_TOTAL - 1)
			shelf_tween.tween_property(_shelf_crate_nodes[ii], "position:y", float(SHELF_CRATE_Y[next_slot]), 0.7)
		await shelf_tween.finished
		if not is_inside_tree():
			return
		if _shelf_sprite != null:
			_shelf_sprite.play_track(0, false)
			_shelf_sprite.stop()
	else:
		SpeechQueue.stop_audio()
		SpeechQueue.play_sfx("SORT:4504", 5)
		_chute_open = true
		_chute_sprite.resume()
		var drop_tween = create_tween()
		drop_tween.tween_property(_crate_node, "position:y", 250.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await drop_tween.finished
		if not is_inside_tree():
			return
		_crate_node.visible = false
		if SpeechQueue.is_playing():
			await SpeechQueue.queue_finished
		if not is_inside_tree():
			return
		_chute_open = false
		_chute_sprite.resume()
		if _current_is_winner:
			_mistake_count += 1
			if _trash_error_tray.size() < ROUND_TARGET_TOTAL:
				_trash_error_tray.append(_current_word)
			_mascot_sprite.load_sheet("SORT256", 4131)
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)

	_refresh_trays()
	if _correct_count + _mistake_count >= ROUND_TARGET_TOTAL:
		_complete_round()
		return
	_spawn_next_word()

func _complete_round():
	_is_round_active = false
	GameData.record_round_completed("sorter", 50 * _skill_level)
	SpeechQueue.stop_audio()
	if _correct_count == ROUND_TARGET_TOTAL:
		var praise_id = CELEBRATION_PRAISE_IDS[randi() % CELEBRATION_PRAISE_IDS.size()]
		_mascot_sprite.load_sheet("SORT256", 4131)
		_mascot_sprite.set_palette(4000)
		_mascot_sprite.visible = true
		_mascot_sprite.play_track(0, false)
		SpeechQueue.play_sequence(["SORT:" + str(praise_id), "SORT:4501"], 5)
	else:
		_mascot_sprite.load_sheet("SORT256", 4132)
		_mascot_sprite.set_palette(4000)
		_mascot_sprite.visible = true
		_mascot_sprite.custom_command.connect(_on_review_custom_command, CONNECT_ONE_SHOT)
		_mascot_sprite.play_track(0, false)
		SpeechQueue.play_speech("SORT:4509", 5)
	await get_tree().create_timer(4.5).timeout
	if is_inside_tree():
		_start_new_round()

func _on_crate_custom_command(cmd_id: int, _val_x: int, _val_y: int, _flags: int):
	if cmd_id == -4100:
		SpeechQueue.play_sfx("SORT:4507", 1)

func _on_strip_custom_command(cmd_id: int, _val_x: int, _val_y: int, _flags: int):
	if cmd_id == -4100:
		SpeechQueue.play_sfx("SORT:4520", 1)

func _on_review_custom_command(cmd_id: int, val_x: int, _val_y: int, _flags: int):
	if cmd_id == -4100:
		SpeechQueue.play_sfx("SORT:4510" if val_x > 0 else "SORT:4509", 2)

func _unhandled_input(event: InputEvent):
	if _in_intro_tutorial:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
			_skip_intro_requested = true
			SpeechQueue.stop_audio()
			SpeechQueue.queue_finished.emit()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_RIGHT:
			_submit_choice(true)
		elif event.keycode == KEY_DOWN or event.keycode == KEY_LEFT or event.keycode == KEY_SPACE:
			_submit_choice(false)
		elif event.keycode == KEY_R:
			_speak_current_rule_and_word()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_menu()
