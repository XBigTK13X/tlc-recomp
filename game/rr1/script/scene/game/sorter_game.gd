extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")
const NFNT_LABEL_SCRIPT = preload("res://scene/component/nfnt_label.gd")

const ROUND_TARGET_TOTAL = 5
const CRATE_SPRITE_IDS = [4060, 4080, 4100]
const LETTER_STRIP_IDS = [4250, 4251, 4252]
const LETTER_STRIP_CHARS = [
	"bcdfghjlmnprstw",
	"bdgmnptx",
	"aeiou"
]
const RABBIT_REACT_IDS = [4020, 4210, 4220, 4230]

var _active_slot_index: int = 0
var _target_letter: String = "b"
var _pattern: String = "b__"
var _skill_level: int = 1
var _current_word: String = ""
var _current_is_winner: bool = true
var _correct_count: int = 0
var _mistake_count: int = 0
var _crate_x: float = 40.0
var _crate_speed: float = 28.0
var _is_round_active: bool = true
var _chute_open: bool = false
var _used_words: Dictionary = {}
var _keep_tray: Array[Dictionary] = []
var _trash_error_tray: Array[String] = []

var _popup_overlay: CanvasLayer = null
var _crate_node: Node2D = null
var _crate_sprite: Node2D = null
var _word_label: Node2D = null
var _pattern_label: Node2D = null
var _shelf_labels: Array = []
var _trash_labels: Array = []
var _mascot_sprite: Node2D = null
var _mouse_sprite: Node2D = null
var _chute_sprite: Node2D = null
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
	_spawn_aseq(4160, Vector2.ZERO, false)
	_pattern_label = NFNT_LABEL_SCRIPT.new()
	_pattern_label.position = Vector2(262, 28)
	add_child(_pattern_label)
	_pattern_label.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.0, 1.0), true)

	_spawn_aseq(4090, Vector2.ZERO, true)
	for ii in range(ROUND_TARGET_TOTAL):
		var shelf_lbl = NFNT_LABEL_SCRIPT.new()
		shelf_lbl.position = Vector2(436, 84 + ii * 44)
		add_child(shelf_lbl)
		shelf_lbl.setup("FONT", 50, "", Color(0.0, 0.0, 0.0, 1.0), true)
		_shelf_labels.append(shelf_lbl)

		var trash_lbl = NFNT_LABEL_SCRIPT.new()
		trash_lbl.position = Vector2(264, 224 + ii * 16)
		add_child(trash_lbl)
		trash_lbl.setup("FONT", 50, "", Color(0.8, 0.0, 0.0, 1.0), true)
		_trash_labels.append(trash_lbl)

	_chute_sprite = _spawn_aseq(4110, Vector2.ZERO, false)
	_add_hit_zone(self, Vector2(188, 134), Vector2(96, 80), _toggle_chute)

	_spawn_aseq(4240, Vector2(396, 182), true)
	_spawn_aseq(4140, Vector2.ZERO, false)

	_strip_sprite = _spawn_aseq(LETTER_STRIP_IDS[0], Vector2(12, 26), false)
	_strip_sprite.custom_command.connect(_on_strip_custom_command)
	_strip_hit_layer = Node2D.new()
	add_child(_strip_hit_layer)

	_mascot_sprite = _spawn_aseq(4010, Vector2(360, 184), true)
	_mouse_sprite = _spawn_aseq(4180, Vector2(16, 232), true)
	_add_hit_zone(self, Vector2(16, 232), Vector2(80, 96), func(): _popup_overlay.open_menu())

	var pointer_sprite = _spawn_aseq(4070, Vector2.ZERO, false)
	pointer_sprite.visible = false

	_trash_anim_sprite = _spawn_aseq(4120, Vector2(218, 160), false)
	_trash_anim_sprite.visible = false
	_trash_anim_sprite.track_finished.connect(func(_idx: int): _trash_anim_sprite.visible = false)

	_celeb_sprite = _spawn_aseq(4130, Vector2.ZERO, false)
	_celeb_sprite.visible = false
	_celeb_sprite.z_index = 10

	_go_sprite = _spawn_aseq(4170, Vector2(448, 30), false)
	var go_area = _add_hit_zone(self, Vector2(448, 30), Vector2(48, 40), _on_go_pressed)
	go_area.mouse_entered.connect(func():
		if _go_sprite.get_cel_count() > 1:
			_go_sprite.show_cel(1)
	)
	go_area.mouse_exited.connect(func(): _go_sprite.show_cel(0))

	_crate_node = Node2D.new()
	_crate_node.position = Vector2(40, 114)
	add_child(_crate_node)
	_crate_sprite = _spawn_aseq(4080, Vector2.ZERO, false, _crate_node)
	_crate_sprite.custom_command.connect(_on_crate_custom_command)
	_word_label = NFNT_LABEL_SCRIPT.new()
	_word_label.position = Vector2(54, 20)
	_crate_node.add_child(_word_label)
	_word_label.setup("RR1_SND", 500, "", Color(0.0, 0.0, 0.0, 1.0), true)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else self
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("SORT256", res_id):
		sprite_node.set_palette(4000)
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
		else:
			sprite_node.show_cel(0)
	target_parent.add_child(sprite_node)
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
	_chute_sprite.show_cel(0)
	_celeb_sprite.visible = false
	_celeb_sprite.stop()
	_card_speed_update()
	_pick_round_pattern()
	_rebuild_letter_strip()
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

func _rebuild_letter_strip():
	for child in _strip_hit_layer.get_children():
		child.queue_free()
	if _skill_level == 4:
		_strip_sprite.visible = false
		return
	var strip_idx = 0 if _active_slot_index == 0 else (1 if _active_slot_index == 2 else 2)
	_strip_sprite.visible = true
	_strip_sprite.load_sheet("SORT256", LETTER_STRIP_IDS[strip_idx])
	_strip_sprite.set_palette(4000)
	_strip_sprite.show_cel(0)
	var letters: String = LETTER_STRIP_CHARS[strip_idx]
	var step_x = 14.0
	for ii in range(letters.length()):
		var letter_ch = letters[ii]
		_add_hit_zone(_strip_hit_layer, Vector2(12.0 + float(ii) * step_x, 26.0), Vector2(step_x, 24.0), func():
			_on_strip_letter_clicked(letter_ch)
		)

func _on_strip_letter_clicked(letter_ch: String):
	if not _is_round_active or _skill_level == 4:
		return
	_target_letter = letter_ch
	_pattern = _build_pattern(_active_slot_index, _target_letter)
	_pattern_label.set_text(_pattern)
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
			var color_val = Color(0.0, 0.0, 0.0, 1.0) if bool(item["correct"]) else Color(0.8, 0.0, 0.0, 1.0)
			_shelf_labels[ii].set_color(color_val)
			_shelf_labels[ii].set_text(str(item["word"]))
		else:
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
	var crate_id = CRATE_SPRITE_IDS[randi() % CRATE_SPRITE_IDS.size()]
	_crate_sprite.load_sheet("SORT256", crate_id)
	_crate_sprite.set_palette(4000)
	_crate_sprite.show_cel(0)
	_word_label.set_text(_current_word)
	_crate_x = 36.0
	_crate_node.position = Vector2(_crate_x, 114.0)
	_is_round_active = true
	_speak_current_rule_and_word()

func _speak_current_rule_and_word():
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if not word_clip.is_empty():
		SpeechQueue.play_speech(word_clip, 2)

func _toggle_chute():
	if not _is_round_active:
		return
	_chute_open = not _chute_open
	if _chute_sprite.get_cel_count() > 1:
		_chute_sprite.show_cel(1 if _chute_open else 0)

func _on_go_pressed():
	if not _is_round_active:
		return
	if GameData.get_speed_off():
		_submit_choice(not _chute_open)
	else:
		_speak_current_rule_and_word()

func _process(delta: float):
	if not _is_round_active or _popup_overlay.is_open():
		return
	if GameData.get_speed_off():
		return
	_crate_x += _crate_speed * delta
	_crate_node.position.x = _crate_x
	if _crate_x >= 240.0:
		_submit_choice(not _chute_open)

func _submit_choice(player_kept: bool):
	if not _is_round_active:
		return
	var word_clip = GameData.get_word_audio_clip(_current_word)
	if player_kept:
		var is_correct = _current_is_winner
		if is_correct:
			_correct_count += 1
			_mascot_sprite.load_sheet("SORT256", RABBIT_REACT_IDS[randi() % RABBIT_REACT_IDS.size()])
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)
			_mouse_sprite.load_sheet("SORT256", 4190)
			_mouse_sprite.set_palette(4000)
			_mouse_sprite.play_track(0, false)
			if not word_clip.is_empty():
				SpeechQueue.play_speech(word_clip, 2)
		else:
			_mistake_count += 1
			_mascot_sprite.load_sheet("SORT256", 4131)
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)
			_popup_overlay.play_wrong_answer_cue()
		if _keep_tray.size() < ROUND_TARGET_TOTAL:
			_keep_tray.append({"word": _current_word, "correct": is_correct})
	else:
		_trash_anim_sprite.visible = true
		_trash_anim_sprite.play_track(0, false)
		if _current_is_winner:
			_mistake_count += 1
			if _trash_error_tray.size() < ROUND_TARGET_TOTAL:
				_trash_error_tray.append(_current_word)
			_mascot_sprite.load_sheet("SORT256", 4131)
			_mascot_sprite.set_palette(4000)
			_mascot_sprite.play_track(0, false)
			_popup_overlay.play_wrong_answer_cue()
		else:
			_correct_count += 1
			if not word_clip.is_empty():
				SpeechQueue.play_speech(word_clip, 2)

	_refresh_trays()
	if _correct_count + _mistake_count >= ROUND_TARGET_TOTAL:
		_complete_round()
		return
	_spawn_next_word()

func _complete_round():
	_is_round_active = false
	GameData.record_round_completed("sorter", 50 * _skill_level)
	if _correct_count == ROUND_TARGET_TOTAL:
		_celeb_sprite.load_sheet("SORT256", 4130)
		_celeb_sprite.set_palette(4000)
		_celeb_sprite.position = Vector2.ZERO
		_celeb_sprite.visible = true
		_celeb_sprite.play_track(0, false)
		SpeechQueue.play_sequence(["SORT:4000", "SORT:4500"], 3)
	else:
		_mascot_sprite.load_sheet("SORT256", 4132)
		_mascot_sprite.set_palette(4000)
		_mascot_sprite.custom_command.connect(_on_review_custom_command, CONNECT_ONE_SHOT)
		_mascot_sprite.play_track(0, false)
		SpeechQueue.play_speech("SORT:4509", 3)
	await get_tree().create_timer(2.0).timeout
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
	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
		elif event.keycode == KEY_LEFT:
			_submit_choice(true)
		elif event.keycode == KEY_RIGHT:
			_submit_choice(false)
		elif event.keycode == KEY_SPACE:
			_toggle_chute()
		elif event.keycode == KEY_R:
			_speak_current_rule_and_word()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_menu()
