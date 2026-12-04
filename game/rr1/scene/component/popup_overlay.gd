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
var _screen_palette_id: int = 900
var _blocker: ColorRect = null
var _hit_layer: Control = null
var _root_node: Node2D = null
var _frame_sprite: Node2D = null
var _ears_sprite: Node2D = null
var _header_sprite: Node2D = null
var _content_sprite: Node2D = null
var _celebration_sprite: Node2D = null
var _button_container: Node2D = null
var _level_container: Node2D = null
var _speech_btn_sprite: Node2D = null
var _sound_btn_sprite: Node2D = null
var _speed_btn_sprite: Node2D = null
var _active_mode: String = ""
var _edu_page: int = 0
var _speed_off: bool = false
var _confirm_callback: Callable = Callable()

func _ready():
	visible = false
	_blocker = ColorRect.new()
	_blocker.size = Vector2(512, 384)
	_blocker.color = Color(0.0, 0.0, 0.0, 0.0)
	_blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blocker)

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
	_celebration_sprite = _spawn_aseq(22145, Vector2(224, 140), _root_node)
	_celebration_sprite.visible = false

	_button_container = Node2D.new()
	_root_node.add_child(_button_container)

	_level_container = Node2D.new()
	_root_node.add_child(_level_container)

	_hit_layer = Control.new()
	_hit_layer.size = Vector2(512, 384)
	_hit_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hit_layer)

	_speed_off = GameData.get_speed_off()
	_set_modal_active(false)

func setup(activity_key: String):
	_activity_key = activity_key

func set_screen_palette(palette_id: int):
	_screen_palette_id = palette_id
	_apply_palette_recursive(_root_node)

func _apply_palette_recursive(node: Node):
	if node == null:
		return
	if node.has_method("set_palette"):
		node.set_palette(_screen_palette_id)
	for child in node.get_children():
		_apply_palette_recursive(child)

func open_menu():
	_active_mode = "menu"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = true
	_ears_sprite.visible = true
	_add_hit_zone(Vector2(0, 0), Vector2(58, 384), close_popup)
	_add_hit_zone(Vector2(451, 0), Vector2(61, 384), close_popup)
	_add_hit_zone(Vector2(382, 4), Vector2(67, 66), close_popup)

	_add_sprite_button(22001, Vector2(124, 34), Vector2(80, 95), open_help, 22002)
	_add_sprite_button(22002, Vector2(210, 34), Vector2(80, 95), open_education, 22000)
	_add_sprite_button(22003, Vector2(296, 34), Vector2(80, 95), open_levels, 22005)

	if _activity_key == "hub":
		_add_sprite_button(22004, Vector2(210, 136), Vector2(80, 95), _goto_sign_in, 22036)
	elif _activity_key == "match" or _activity_key == "label":
		_add_sprite_button(22134, Vector2(99, 136), Vector2(80, 95), open_levels, 0)
		_add_sprite_button(22011, Vector2(185, 136), Vector2(131, 95), _goto_hub, 22010)
	elif _activity_key == "sorter":
		_speed_off = GameData.get_speed_off()
		_speed_btn_sprite = _add_sprite_button(22143, Vector2(99, 136), Vector2(80, 95), _toggle_speed, 0)
		_sync_toggle_sprite(_speed_btn_sprite, not _speed_off)
		_add_sprite_button(22011, Vector2(185, 136), Vector2(131, 95), _goto_hub, 22010)
		_add_sprite_button(22155, Vector2(321, 136), Vector2(80, 95), open_levels, 0)
	else:
		_add_sprite_button(22011, Vector2(185, 136), Vector2(131, 95), _goto_hub, 22010)

	_speech_btn_sprite = _add_sprite_button(22005, Vector2(124, 237), Vector2(80, 95), _toggle_speech, 0)
	_sync_toggle_sprite(_speech_btn_sprite, SpeechQueue.speech_enabled)
	_sound_btn_sprite = _add_sprite_button(22006, Vector2(210, 237), Vector2(80, 95), _toggle_sound, 0)
	_sync_toggle_sprite(_sound_btn_sprite, SpeechQueue.sound_enabled)
	_add_sprite_button(22007, Vector2(296, 237), Vector2(80, 95), open_quit, 0)

	if GameData.is_control_panel_first_open():
		GameData.mark_control_panel_opened()
		SpeechQueue.play_speech("POPUP:22046", 5)

func open_help():
	_active_mode = "help"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = true
	_ears_sprite.visible = true
	_show_activity_header()
	var panels: Array = EDUCATION_PANELS.get(_activity_key, [22103])
	_content_sprite.load_sheet("POPUP256", int(panels[0]))
	_content_sprite.set_palette(_screen_palette_id)
	_content_sprite.position = Vector2(105, 52)
	_content_sprite.visible = true
	_clear_children(_button_container)
	_add_sprite_button(22002, Vector2(105, 272), Vector2(80, 95), open_education, 22002)
	_add_sprite_button(22003, Vector2(215, 272), Vector2(80, 95), open_levels, 22003)
	_add_sprite_button(22010, Vector2(325, 272), Vector2(80, 95), close_popup, 0)

func open_education():
	_active_mode = "education"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = true
	_ears_sprite.visible = true
	_show_activity_header()
	var panels: Array = EDUCATION_PANELS.get(_activity_key, EDUCATION_PANELS["hub"])
	_edu_page = posmod(_edu_page, panels.size())
	_content_sprite.load_sheet("POPUP256", int(panels[_edu_page]))
	_content_sprite.set_palette(_screen_palette_id)
	_content_sprite.position = Vector2(105, 52)
	_content_sprite.visible = true
	_clear_children(_button_container)
	_add_sprite_button(22100, Vector2(72, 224), Vector2(80, 42), func(): _set_edu_page(0), 0)
	_add_sprite_button(22101, Vector2(216, 224), Vector2(80, 42), func(): _set_edu_page(1), 0)
	_add_sprite_button(22102, Vector2(360, 224), Vector2(80, 42), func(): _set_edu_page(2), 0)
	_add_sprite_button(22008, Vector2(105, 272), Vector2(80, 95), _prev_edu_page, 0)
	_add_sprite_button(22009, Vector2(215, 272), Vector2(80, 95), _next_edu_page, 0)
	_add_sprite_button(22010, Vector2(325, 272), Vector2(80, 95), close_popup, 0)

func open_levels():
	_active_mode = "levels"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = true
	_ears_sprite.visible = true
	_show_activity_header()
	_clear_children(_button_container)
	_clear_children(_level_container)
	_speed_off = GameData.get_speed_off()
	_spawn_aseq(22121, Vector2(170, 44), _level_container)
	var row_count = 6 if _activity_key == "match" else 4
	var row_step = 24 if row_count == 6 else 34
	var start_y = 48 if row_count == 6 else 54
	for ii in range(row_count):
		var level_num = ii + 1
		var row_id = LEVEL_ROW_IDS[ii]
		var badge_id = LEVEL_BADGE_IDS[ii]
		var row_pos = Vector2(96, start_y + ii * row_step)
		_add_sprite_button(row_id, row_pos, Vector2(188, row_step - 2), func(): _choose_level(level_num), 22012 + ii, _level_container)
		_spawn_aseq(badge_id, Vector2(304, start_y + ii * row_step), _level_container)
	_add_sprite_button(22134, Vector2(96, 200), Vector2(80, 95), func(): _choose_level(1), 22016, _level_container)
	_speed_btn_sprite = _add_sprite_button(22143, Vector2(204, 200), Vector2(80, 95), _toggle_speed, 22017, _level_container)
	_sync_toggle_sprite(_speed_btn_sprite, not _speed_off)
	_add_sprite_button(22155, Vector2(312, 200), Vector2(80, 95), func(): _choose_level(row_count), 22018, _level_container)
	_add_sprite_button(22010, Vector2(215, 294), Vector2(80, 95), close_popup, 0)

func open_quit():
	_active_mode = "quit"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = false
	_ears_sprite.visible = false
	_confirm_callback = _confirm_quit
	_spawn_aseq(22149, Vector2(100, 110), _button_container)
	_spawn_aseq(22153, Vector2(120, 130), _button_container)
	_add_hit_zone(Vector2(246, 220), Vector2(63, 23), close_popup)
	_add_hit_zone(Vector2(324, 217), Vector2(74, 30), _confirm_quit)
	SpeechQueue.play_sequence(["POPUP:22001"])

func open_sign_in_notice(is_roster_full: bool):
	_active_mode = "notice"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = false
	_ears_sprite.visible = false
	_confirm_callback = close_popup
	_spawn_aseq(22148, Vector2(100, 110), _button_container)
	_spawn_aseq(22151 if is_roster_full else 22152, Vector2(120, 130), _button_container)
	_add_hit_zone(Vector2(327, 217), Vector2(74, 30), close_popup)

func open_delete_confirm(on_confirm: Callable = Callable()):
	_active_mode = "delete_confirm"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = false
	_ears_sprite.visible = false
	var confirm_action = func():
		if on_confirm.is_valid():
			on_confirm.call()
		close_popup()
	_confirm_callback = confirm_action
	_spawn_aseq(22149, Vector2(100, 110), _button_container)
	_spawn_aseq(22152, Vector2(120, 130), _button_container)
	_add_hit_zone(Vector2(246, 220), Vector2(63, 23), close_popup)
	_add_hit_zone(Vector2(324, 217), Vector2(74, 30), confirm_action)

func show_celebration(is_big: bool = true):
	_active_mode = "celebration"
	_reset_views()
	_set_modal_active(true)
	_frame_sprite.visible = true
	_ears_sprite.visible = true
	_show_activity_header()
	var celeb_id = 22146 if is_big else 22145
	_celebration_sprite.load_sheet("POPUP256", celeb_id)
	_celebration_sprite.set_palette(_screen_palette_id)
	_celebration_sprite.position = Vector2(224, 150)
	_celebration_sprite.visible = true
	if _celebration_sprite.get_track_count() > 0:
		_celebration_sprite.play_track(0, true)
	_clear_children(_button_container)
	_add_sprite_button(22010, Vector2(215, 272), Vector2(80, 95), close_popup, 22020)
	var cue_id = 22020 + (randi() % 8)
	SpeechQueue.play_sequence(["POPUP:" + str(cue_id)])

func play_wrong_answer_cue():
	pass

func close_popup():
	_set_modal_active(false)
	_active_mode = ""
	_confirm_callback = Callable()
	if _celebration_sprite != null:
		_celebration_sprite.stop()
	overlay_closed.emit()

func _set_modal_active(is_active: bool):
	visible = is_active
	if is_active:
		SpeechQueue.stop_audio()
	if _blocker != null:
		_blocker.mouse_filter = Control.MOUSE_FILTER_STOP if is_active else Control.MOUSE_FILTER_IGNORE
	if _hit_layer != null:
		_hit_layer.visible = is_active

func is_open() -> bool:
	return visible

func _unhandled_input(event: InputEvent):
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_popup()
		elif (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and _confirm_callback.is_valid():
			get_viewport().set_input_as_handled()
			_confirm_callback.call()

func _reset_views():
	_content_sprite.visible = false
	_celebration_sprite.visible = false
	_celebration_sprite.stop()
	_header_sprite.visible = false
	_confirm_callback = Callable()
	_clear_children(_button_container)
	_clear_children(_level_container)
	_clear_children(_hit_layer)

func _show_activity_header():
	if HEADER_SPRITES.has(_activity_key):
		_header_sprite.load_sheet("POPUP256", int(HEADER_SPRITES[_activity_key]))
		_header_sprite.set_palette(_screen_palette_id)
		_header_sprite.position = Vector2(58, 3)
		_header_sprite.visible = true

func _set_edu_page(page_idx: int):
	_edu_page = page_idx
	open_education()

func _prev_edu_page():
	_edu_page -= 1
	open_education()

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

func _sync_toggle_sprite(sprite_node: Node2D, is_on: bool):
	if sprite_node == null:
		return
	var target_track = 0 if is_on else 1
	if sprite_node.get_track_count() > target_track:
		sprite_node.play_track(target_track, false)
	elif sprite_node.get_cel_count() > target_track:
		sprite_node.show_cel(target_track)

func _toggle_speed():
	_speed_off = not _speed_off
	GameData.set_speed_off(_speed_off)
	_sync_toggle_sprite(_speed_btn_sprite, not _speed_off)
	SpeechQueue.play_sequence(["POPUP:22017"])

func _toggle_speech():
	SpeechQueue.speech_enabled = not SpeechQueue.speech_enabled
	_sync_toggle_sprite(_speech_btn_sprite, SpeechQueue.speech_enabled)
	if SpeechQueue.speech_enabled:
		SpeechQueue.play_sequence(["POPUP:22005"])

func _toggle_sound():
	SpeechQueue.sound_enabled = not SpeechQueue.sound_enabled
	_sync_toggle_sprite(_sound_btn_sprite, SpeechQueue.sound_enabled)
	if SpeechQueue.sound_enabled:
		SpeechQueue.play_sfx("POPUP:22006", 2)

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
	parent_node.add_child(sprite_node)
	if sprite_node.load_sheet("POPUP256", res_id):
		sprite_node.set_palette(_screen_palette_id)
		sprite_node.show_cel(0)
	return sprite_node

func _add_hit_zone(pos: Vector2, hit_size: Vector2, handler: Callable) -> Control:
	var hit_box = Control.new()
	hit_box.position = pos
	hit_box.size = hit_size
	hit_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit_layer.add_child(hit_box)
	hit_box.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handler.call()
		elif event is InputEventScreenTouch and event.pressed:
			handler.call()
	)
	return hit_box

func _add_sprite_button(res_id: int, pos: Vector2, hit_size: Vector2, handler: Callable, audio_id: int = 0, parent_node: Node = null) -> Node2D:
	var target_parent = parent_node if parent_node != null else _button_container
	var sprite_node = _spawn_aseq(res_id, pos, target_parent)
	var click_handler = func():
		handler.call()
		if audio_id > 0 and GameData.has_audio_clip("POPUP:" + str(audio_id)):
			SpeechQueue.stop_audio()
			SpeechQueue.play_speech("POPUP:" + str(audio_id), 5)
	var hit_box = _add_hit_zone(pos, hit_size, click_handler)
	hit_box.mouse_entered.connect(func():
		var is_toggle = sprite_node == _speech_btn_sprite or sprite_node == _sound_btn_sprite or sprite_node == _speed_btn_sprite
		if not is_toggle and sprite_node.get_cel_count() > 1:
			sprite_node.show_cel(1)
	)
	hit_box.mouse_exited.connect(func():
		if sprite_node == _speech_btn_sprite:
			_sync_toggle_sprite(_speech_btn_sprite, SpeechQueue.speech_enabled)
		elif sprite_node == _sound_btn_sprite:
			_sync_toggle_sprite(_sound_btn_sprite, SpeechQueue.sound_enabled)
		elif sprite_node == _speed_btn_sprite:
			_sync_toggle_sprite(_speed_btn_sprite, not _speed_off)
		else:
			sprite_node.show_cel(0)
	)
	return sprite_node

func _clear_children(node: Node):
	for child in node.get_children():
		child.queue_free()
