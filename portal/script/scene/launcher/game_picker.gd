extends Control

static func init_container() -> Control:
	return Control.new()

func _ready() -> void:
	var background = ColorRect.new()
	background.color = Color(0.07, 0.09, 0.14)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)
	var title = Label.new()
	title.text = "The Learning Company Portal"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	column.add_child(title)
	var buttons = []
	if OS.is_debug_build():
		buttons.append(_button(column, "Pack Spike", func(): Portal.Scenes.goto(Portal.Scenes.PACK_SPIKE)))
	buttons.append(_button(column, "Quit", func(): Portal.Scenes.quit()))
	buttons[0].call_deferred("grab_focus")

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 72)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
