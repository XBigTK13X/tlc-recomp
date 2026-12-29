extends Control

const LauncherUi = preload("res://script/scene/launcher/launcher_ui.gd")
const VOLUME_STEP = 10

static func init_container() -> Control:
	return Control.new()

var fullscreen_button: CheckButton
var scaling_button: OptionButton
var smoothing_button: OptionButton
var volume_slider: HSlider

func _ready() -> void:
	LauncherUi.add_background(self)
	var page = LauncherUi.add_page(self)
	LauncherUi.add_title(page, "Settings")
	var center = CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(center)
	var form = GridContainer.new()
	form.columns = 2
	form.add_theme_constant_override("h_separation", 32)
	form.add_theme_constant_override("v_separation", 24)
	center.add_child(form)
	fullscreen_button = CheckButton.new()
	fullscreen_button.button_pressed = Portal.Settings.fullscreen()
	fullscreen_button.toggled.connect(func(enabled): Portal.Settings.set_fullscreen(enabled))
	_add_row(form, "Fullscreen (F11)", fullscreen_button)
	scaling_button = OptionButton.new()
	scaling_button.add_item("Fit to screen")
	scaling_button.add_item("Whole-pixel scaling")
	scaling_button.selected = Portal.Settings.SCALING_MODES.find(Portal.Settings.scaling_mode())
	scaling_button.item_selected.connect(func(index): Portal.Settings.set_scaling_mode(Portal.Settings.SCALING_MODES[index]))
	_add_row(form, "Scaling", scaling_button)
	smoothing_button = OptionButton.new()
	smoothing_button.add_item("Off")
	smoothing_button.add_item("Soft pixels")
	smoothing_button.add_item("Smooth edges")
	smoothing_button.selected = Portal.Settings.PICTURE_SMOOTHING_MODES.find(Portal.Settings.picture_smoothing())
	smoothing_button.item_selected.connect(func(index): Portal.Settings.set_picture_smoothing(Portal.Settings.PICTURE_SMOOTHING_MODES[index]))
	_add_row(form, "Picture smoothing", smoothing_button)
	volume_slider = HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.step = VOLUME_STEP
	volume_slider.value = Portal.Settings.master_volume_percent()
	volume_slider.custom_minimum_size = Vector2(320, 48)
	volume_slider.value_changed.connect(func(value): Portal.Settings.set_master_volume_percent(int(value)))
	_add_row(form, "Volume", volume_slider)
	var row = LauncherUi.add_button_row(page)
	LauncherUi.add_button(row, "Back", go_back)
	fullscreen_button.call_deferred("grab_focus")

func on_back_requested() -> void:
	go_back()

func go_back() -> void:
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()

func _add_row(form: GridContainer, label_text: String, control: Control) -> void:
	var label = Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", LauncherUi.BODY_FONT_SIZE)
	form.add_child(label)
	control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, 48.0)
	control.add_theme_font_size_override("font_size", LauncherUi.BODY_FONT_SIZE)
	form.add_child(control)
