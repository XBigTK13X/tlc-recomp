extends Control

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")

var _aseq_sprite: Node2D = null
var _sources: Array[String] = []
var _source_index: int = 0
var _res_ids: Array = []
var _res_index: int = 0
var _track_index: int = 0
var _cel_index: int = 0
var _loop_enabled: bool = true

var _source_label: Label = null
var _sheet_label: Label = null
var _track_label: Label = null
var _event_label: Label = null
var _cel_label: Label = null

func _ready():
	_build_ui()
	_sources = GameData.get_sprite_sources()
	if not _sources.is_empty():
		_load_source(0)

func _build_ui():
	var background = ColorRect.new()
	background.color = Color(0.12, 0.14, 0.18, 1.0)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var stage = Node2D.new()
	stage.name = "Stage"
	stage.position = Vector2(20, 60)
	add_child(stage)

	_aseq_sprite = ASEQ_SPRITE_SCENE.instantiate()
	stage.add_child(_aseq_sprite)
	_aseq_sprite.event_stepped.connect(_on_event_stepped)
	_aseq_sprite.track_finished.connect(_on_track_finished)

	var top_bar = HBoxContainer.new()
	top_bar.position = Vector2(8, 6)
	top_bar.size = Vector2(496, 26)
	top_bar.add_theme_constant_override("separation", 4)
	add_child(top_bar)

	_add_button(top_bar, "<DLL", _prev_source)
	_source_label = _add_label(top_bar, "DLL", 80)
	_add_button(top_bar, "DLL>", _next_source)

	_add_button(top_bar, "<ID", _prev_sheet)
	_sheet_label = _add_label(top_bar, "ID", 64)
	_add_button(top_bar, "ID>", _next_sheet)

	_add_button(top_bar, "<TRK", _prev_track)
	_track_label = _add_label(top_bar, "TRK", 56)
	_add_button(top_bar, "TRK>", _next_track)

	_add_button(top_bar, "Hub", func(): Scenes.goto(Scenes.STATION_HUB))

	var bottom_bar = HBoxContainer.new()
	bottom_bar.position = Vector2(8, 350)
	bottom_bar.size = Vector2(496, 28)
	bottom_bar.add_theme_constant_override("separation", 4)
	add_child(bottom_bar)

	_add_button(bottom_bar, "Play", _play_current)
	_add_button(bottom_bar, "Stop", func(): _aseq_sprite.stop())
	_add_button(bottom_bar, "<Cel", _prev_cel)
	_cel_label = _add_label(bottom_bar, "Cel 0", 56)
	_add_button(bottom_bar, "Cel>", _next_cel)
	_event_label = _add_label(bottom_bar, "cmd:- flags:-", 220)

func _add_button(parent_node: Node, button_text: String, handler: Callable) -> Button:
	var button = Button.new()
	button.text = button_text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(handler)
	parent_node.add_child(button)
	return button

func _add_label(parent_node: Node, initial_text: String, min_width: float) -> Label:
	var label = Label.new()
	label.text = initial_text
	label.custom_minimum_size = Vector2(min_width, 22)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	parent_node.add_child(label)
	return label

func _load_source(index_value: int):
	if _sources.is_empty():
		return
	_source_index = posmod(index_value, _sources.size())
	var source_name = _sources[_source_index]
	_res_ids = GameData.get_sprite_ids_for_source(source_name)
	_source_label.text = source_name
	_res_index = 0
	_load_sheet(0)

func _load_sheet(index_value: int):
	if _res_ids.is_empty():
		return
	_res_index = posmod(index_value, _res_ids.size())
	var source_name = _sources[_source_index]
	var res_id = int(_res_ids[_res_index])
	_aseq_sprite.load_sheet(source_name, res_id)
	_sheet_label.text = str(res_id) + " (" + str(_aseq_sprite.get_cel_count()) + ")"
	_track_index = 0
	_cel_index = 0
	_update_cel_label()
	_play_current()

func _play_current():
	var track_count = _aseq_sprite.get_track_count()
	if track_count <= 0:
		_track_label.text = "0/0"
		_event_label.text = "no tracks"
		return
	_track_index = posmod(_track_index, track_count)
	_track_label.text = str(_track_index) + "/" + str(track_count)
	_aseq_sprite.play_track(_track_index, _loop_enabled)

func _prev_source():
	_load_source(_source_index - 1)

func _next_source():
	_load_source(_source_index + 1)

func _prev_sheet():
	_load_sheet(_res_index - 1)

func _next_sheet():
	_load_sheet(_res_index + 1)

func _prev_track():
	_track_index -= 1
	_play_current()

func _next_track():
	_track_index += 1
	_play_current()

func _prev_cel():
	var cel_count = _aseq_sprite.get_cel_count()
	if cel_count <= 0:
		return
	_aseq_sprite.stop()
	_cel_index = posmod(_cel_index - 1, cel_count)
	_aseq_sprite.show_cel(_cel_index)
	_update_cel_label()

func _next_cel():
	var cel_count = _aseq_sprite.get_cel_count()
	if cel_count <= 0:
		return
	_aseq_sprite.stop()
	_cel_index = posmod(_cel_index + 1, cel_count)
	_aseq_sprite.show_cel(_cel_index)
	_update_cel_label()

func _update_cel_label():
	_cel_label.text = "Cel " + str(_cel_index) + "/" + str(_aseq_sprite.get_cel_count())

func _on_event_stepped(event_index: int, event_data: Dictionary):
	var cmd_value = int(event_data.get("cel_or_cmd", -1))
	var flags_value = int(event_data.get("flags", 0))
	var pos_x = int(event_data.get("x", 0))
	var pos_y = int(event_data.get("y", 0))
	_event_label.text = "ev:%d xy:(%d,%d) cmd:%d flg:%d" % [event_index, pos_x, pos_y, cmd_value, flags_value]

func _on_track_finished(_finished_track: int):
	pass
