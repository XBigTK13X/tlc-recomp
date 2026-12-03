extends CanvasLayer

signal level_selected(level: int)
signal overlay_closed

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

const HEADER_SPRITES = {
	"match": 22156,
	"sorter": 22157,
	"label": 22158,
	"train": 22159
}

const EDUCATION_PANELS = {
	"hub": [22103, 22104, 22105, 22106, 22107, 22108, 22109],
	"match": [22110, 22144],
	"sorter": [22113, 22114],
	"label": [22112, 22144],
	"train": [22111, 22144]
}

const LEVEL_ROW_IDS = [22115, 22116, 22117, 22118, 22119, 22120]
const LEVEL_BADGE_IDS = [22122, 22123, 22124, 22125, 22126, 22127, 22128, 22129, 22130, 22131, 22132, 22133]

var _activity_key: String = "hub"
var _dimmer: ColorRect = null
var _root_node: Node2D = null
var _frame_sprite: Node2D = null
var _ears_sprite: Node2D = null
var _header_sprite: Node2D = null
var _content_sprite: Node2D = null
var _celebration_sprite: Node2D = null
var _button_container: Node2D = null
var _level_container: Node2D = null
var _dialog_text_sprite: Node2D = null
var _info_label: Label = null
var _active_mode: String = ""
var _edu_page: int = 0
var _speed_off: bool = false

func _ready():
	visible = false
	_dimmer = ColorRect.new()
	_dimmer.size = Vector2(512, 384)
	_dimmer.color = Color(0.0, 0.0, 0.0, 0.55)
	_dimmer.visible = false
	_dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dimmer)

	_root_node = Node2D.new()
	add_child(_root_node)

	_frame_sprite = _spawn_aseq(22000, Vector2(58, 3), _root_node)
	_ears_sprite = _spawn_aseq(22012, Vector2(385, 9), _root_node)
	if _ears_sprite != null and _ears_sprite.get_track_count() > 0:
		_ears_sprite.play_track(0, true)
	_header_sprite = _spawn_aseq(22156, Vector2(58, 3), _root_node)
	_header_sprite.visible = false
	_content_sprite = _spawn_aseq(22103, Vector2(105, 52), _root_node)
	_content_sprite.visible = false
	_dialog_text_sprite = _spawn_aseq(22153, Vector2(102, 84), _root_node)
	_dialog_text_sprite.visible = false
	_celebration_sprite = _spawn_aseq(22145, Vector2(224, 140), _root_node)
	_celebration_sprite.visible = false

	_button_container = Node2D.new()
	_root_node.add_child(_button_container)

	_level_container = Node2D.new()
	_root_node.add_child(_level_container)

	_info_label = Label.new()
	_info_label.position = Vector2(88, 28)
	_info_label.size = Vector2(336, 22)
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.add_theme_font_size_override("font_size", 11)
	_info_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78, 1.0))
	_info_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info_label)
	_set_modal_active(false)

func setup(activity_key: String):
	_activity_key = activity_key

func open_menu():
	_active_mode = "menu"
	_reset_views()
	_set_modal_active(true)
	_show_activity_header()
	_info_label.text = "Reader Rabbit Options"
	_clear_children(_button_container)
	var menu_items = [
		{"res_id": 22001, "pos": Vector2(88, 56), "audio": 22000, "action": open_help},
		{"res_id": 22002, "pos": Vector2(180, 56), "audio": 22002, "action": open_education},
		{"res_id": 22003, "pos": Vector2(272, 56), "audio": 22003, "action": open_levels},
		{"res_id": 22004, "pos": Vector2(364, 56), "audio": 22004, "action": _goto_sign_in},
		{"res_id": 22005, "pos": Vector2(88, 162), "audio": 22005, "action": _toggle_speech},
		{"res_id": 22006, "pos": Vector2(180, 162), "audio": 22006, "action": _toggle_sound},
		{"res_id": 22011, "pos": Vector2(272, 162), "audio": 22011, "action": _goto_hub},
		{"res_id": 22007, "pos": Vector2(364, 162), "audio": 22007, "action": open_quit}
	]
	for item in menu_items:
		_add_sprite_button(int(item["res_id"]), item["pos"], Vector2(78, 92), item["action"], int(item["audio"]))
	_add_sprite_button(22101, Vector2(183, 272), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22000"])

func open_help():
	_active_mode = "help"
	_reset_views()
	_set_modal_active(true)
	_show_activity_header()
	var panels: Array = EDUCATION_PANELS.get(_activity_key, [22103])
	_content_sprite.load_sheet("POPUP256", int(panels[0]))
	_content_sprite.position = Vector2(105, 52)
	_content_sprite.visible = true
	_info_label.text = "F1 Help - Click to Continue"
	_clear_children(_button_container)
	_add_sprite_button(22002, Vector2(105, 272), Vector2(80, 95), open_education, 22002)
	_add_sprite_button(22003, Vector2(215, 272), Vector2(80, 95), open_levels, 22003)
	_add_sprite_button(22101, Vector2(325, 272), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22000"])

func open_education():
	_active_mode = "education"
	_reset_views()
	_set_modal_active(true)
	_show_activity_header()
	var panels: Array = EDUCATION_PANELS.get(_activity_key, EDUCATION_PANELS["hub"])
	_edu_page = _edu_page % panels.size()
	_content_sprite.load_sheet("POPUP256", int(panels[_edu_page]))
	_content_sprite.position = Vector2(105, 52)
	_content_sprite.visible = true
	_info_label.text = "Education Guide (%d/%d)" % [_edu_page + 1, panels.size()]
	_clear_children(_button_container)
	_add_sprite_button(22100, Vector2(105, 272), Vector2(74, 88), _next_edu_page, 22009)
	_add_sprite_button(22102, Vector2(215, 272), Vector2(74, 88), open_menu, 22010)
	_add_sprite_button(22101, Vector2(325, 272), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22002"])

func open_levels():
	_active_mode = "levels"
	_reset_views()
	_set_modal_active(true)
	_show_activity_header()
	_info_label.text = "Choose Skill Level (1-4)"
	_clear_children(_button_container)
	_clear_children(_level_container)
	_spawn_aseq(22121, Vector2(170, 52), _level_container)
	for ii in range(4):
		var level_num = ii + 1
		var row_id = LEVEL_ROW_IDS[ii]
		var badge_id = LEVEL_BADGE_IDS[ii]
		var row_pos = Vector2(96, 54 + ii * 34)
		_add_sprite_button(row_id, row_pos, Vector2(188, 28), func(): _choose_level(level_num), 22012 + ii, _level_container)
		_spawn_aseq(badge_id, Vector2(304, 54 + ii * 34), _level_container)
	_add_sprite_button(22134, Vector2(96, 200), Vector2(80, 95), func(): _choose_level(1), 22016, _level_container)
	_add_sprite_button(22143, Vector2(204, 200), Vector2(80, 95), _toggle_speed, 22017, _level_container)
	_add_sprite_button(22155, Vector2(312, 200), Vector2(80, 95), func(): _choose_level(4), 22018, _level_container)
	_add_sprite_button(22101, Vector2(215, 294), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22003"])

func open_quit():
	_active_mode = "quit"
	_reset_views()
	_set_modal_active(true)
	_info_label.text = "Leave Reader Rabbit 1?"
	_clear_children(_button_container)
	_spawn_aseq(22147, Vector2(102, 118), _button_container)
	_spawn_aseq(22153, Vector2(128, 128), _button_container)
	_add_sprite_button(22007, Vector2(138, 238), Vector2(80, 95), _confirm_quit, 22046)
	_add_sprite_button(22101, Vector2(288, 238), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22001", "POPUP:22046"])

func open_sign_in_notice(is_roster_full: bool):
	_active_mode = "notice"
	_reset_views()
	_set_modal_active(true)
	_info_label.text = "Sign-In Notice"
	_clear_children(_button_container)
	_spawn_aseq(22148 if is_roster_full else 22149, Vector2(102, 118), _button_container)
	_spawn_aseq(22151 if is_roster_full else 22152, Vector2(120, 128), _button_container)
	_add_sprite_button(22101, Vector2(215, 238), Vector2(74, 88), close_popup, 22008)
	SpeechQueue.play_sequence(["POPUP:22001"])

func show_celebration(is_big: bool = true):
	_active_mode = "celebration"
	_reset_views()
	_set_modal_active(true)
	_show_activity_header()
	var celeb_id = 22146 if is_big else 22145
	_celebration_sprite.load_sheet("POPUP256", celeb_id)
	_celebration_sprite.position = Vector2(224, 150)
	_celebration_sprite.visible = true
	if _celebration_sprite.get_track_count() > 0:
		_celebration_sprite.play_track(0, true)
	_info_label.text = "Great Job!"
	_clear_children(_button_container)
	_add_sprite_button(22101, Vector2(215, 272), Vector2(74, 88), close_popup, 22020)
	var cue_id = 22020 + (randi() % 8)
	SpeechQueue.play_sequence(["POPUP:" + str(cue_id)])

func play_wrong_answer_cue():
	var cue_id = 22030 + (randi() % 10)
	if GameData.has_audio_clip("POPUP:" + str(cue_id)):
		SpeechQueue.play_sequence(["POPUP:" + str(cue_id)])
	else:
		SpeechQueue.play_sequence(["POPUP:22001"])

func close_popup():
	_set_modal_active(false)
	_active_mode = ""
	if _celebration_sprite != null:
		_celebration_sprite.stop()
	overlay_closed.emit()

func _set_modal_active(is_active: bool):
	visible = is_active
	if _dimmer != null:
		_dimmer.visible = is_active
		_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP if is_active else Control.MOUSE_FILTER_IGNORE

func is_open() -> bool:
	return visible

func _reset_views():
	_content_sprite.visible = false
	_dialog_text_sprite.visible = false
	_celebration_sprite.visible = false
	_celebration_sprite.stop()
	_header_sprite.visible = false
	_clear_children(_button_container)
	_clear_children(_level_container)

func _show_activity_header():
	if HEADER_SPRITES.has(_activity_key):
		_header_sprite.load_sheet("POPUP256", int(HEADER_SPRITES[_activity_key]))
		_header_sprite.position = Vector2(58, 3)
		_header_sprite.visible = true

func _next_edu_page():
	_edu_page += 1
	open_education()

func _choose_level(level_num: int):
	if _activity_key != "hub":
		GameData.set_skill_level(_activity_key, level_num)
	else:
		for key_name in ["sorter", "label", "match", "train"]:
			GameData.set_skill_level(key_name, level_num)
	level_selected.emit(level_num)
	close_popup()

func _toggle_speed():
	_speed_off = not _speed_off
	_info_label.text = "Speed Mode: " + ("Off" if _speed_off else "On")
	SpeechQueue.play_sequence(["POPUP:22017"])

func _toggle_speech():
	SpeechQueue.speech_enabled = not SpeechQueue.speech_enabled
	_info_label.text = "Speech: " + ("On" if SpeechQueue.speech_enabled else "Off")
	_content_sprite.load_sheet("POPUP256", 22150 if SpeechQueue.speech_enabled else 22154)
	_content_sprite.position = Vector2(120, 214)
	_content_sprite.visible = true

func _toggle_sound():
	SpeechQueue.sound_enabled = not SpeechQueue.sound_enabled
	_info_label.text = "Sound FX: " + ("On" if SpeechQueue.sound_enabled else "Off")

func _goto_sign_in():
	close_popup()
	Scenes.goto(Scenes.SIGN_IN_SCREEN)

func _goto_hub():
	close_popup()
	Scenes.goto(Scenes.STATION_HUB)

func _confirm_quit():
	GameData.write_save_data()
	Scenes.quit()

func _spawn_aseq(res_id: int, pos: Vector2, parent_node: Node) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("POPUP256", res_id):
		sprite_node.show_cel(0)
	parent_node.add_child(sprite_node)
	return sprite_node

func _add_sprite_button(res_id: int, pos: Vector2, hit_size: Vector2, handler: Callable, audio_id: int = 0, parent_node: Node = null):
	var target_parent = parent_node if parent_node != null else _button_container
	var sprite_node = _spawn_aseq(res_id, pos, target_parent)
	var area = Area2D.new()
	area.position = pos + hit_size * 0.5
	area.input_pickable = true
	target_parent.add_child(area)
	var shape = RectangleShape2D.new()
	shape.size = hit_size
	var collision = CollisionShape2D.new()
	collision.shape = shape
	area.add_child(collision)
	area.mouse_entered.connect(func():
		if sprite_node.get_cel_count() > 1:
			sprite_node.show_cel(1)
		if audio_id > 0 and GameData.has_audio_clip("POPUP:" + str(audio_id)):
			SpeechQueue.play_if_idle(["POPUP:" + str(audio_id)])
	)
	area.mouse_exited.connect(func():
		sprite_node.show_cel(0)
	)
	area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handler.call()
		elif event is InputEventScreenTouch and event.pressed:
			handler.call()
	)

func _clear_children(node: Node):
	for child in node.get_children():
		child.queue_free()
