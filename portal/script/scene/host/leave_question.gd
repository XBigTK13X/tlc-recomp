extends Control

signal answered(leaving: bool)

const LauncherUi = preload("res://script/scene/launcher/launcher_ui.gd")
const DIM_COLOR = Color(0, 0, 0, 0.6)
const PANEL_MARGIN = 40

var yes_button: Button
var no_button: Button

func _init() -> void:
	name = "LeaveQuestion"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = DIM_COLOR
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = LauncherUi.BACKGROUND_COLOR
	style.set_corner_radius_all(16)
	style.set_content_margin_all(PANEL_MARGIN)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", PANEL_MARGIN)
	panel.add_child(column)
	LauncherUi.add_title(column, "Leave this game?")
	var row = LauncherUi.add_button_row(column)
	yes_button = LauncherUi.add_button(row, "Yes", func(): answered.emit(true))
	no_button = LauncherUi.add_button(row, "No", func(): answered.emit(false))

func open() -> void:
	show()
	no_button.grab_focus()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		answered.emit(false)
