class_name RrsScreen
extends TlcShellScreen

const BEZEL_ROUTE = "bezel"
const OPTIONS_ROUTE = "options"
const QUIT_ROUTE = "quit_question"

var module: RrsModule = null
var score_plate: RrsScorePlate = null
var pad_buttons: Array[Node2D] = []

func _ready() -> void:
	if module != null:
		module.show_cursor()

func session() -> RrsSession:
	return module.session

func words() -> RrsWords:
	return module.words()

func composition(composition_key: String) -> RrsComposition:
	return module.composition(composition_key)

func play_sound(key: String, category: TlcSoundChannel.Category = TlcSoundChannel.Category.EFFECT, loop: bool = false) -> int:
	stop_sound_key(key)
	var handle = module.host.sound_pool.play(key, category, 0.0, loop)
	module.sound_handles[key] = handle
	return handle

func stop_sound_key(key: String) -> void:
	if module.sound_handles.has(key):
		module.host.sound_pool.stop(module.sound_handles[key])
		module.sound_handles.erase(key)

func allows_bezel() -> bool:
	return false

func allows_options() -> bool:
	return false

func can_toggle_options() -> bool:
	return allows_options()

func toggle_options() -> void:
	module.press_options_chord()

func allows_quit_question() -> bool:
	return false

func show_pad(shown: bool) -> void:
	for button in pad_buttons:
		button.visible = shown

func silence_sounds() -> void:
	if module.host.sound_pool != null:
		module.host.sound_pool.stop_all()
	module.sound_handles.clear()

func open_quit_question() -> void:
	module.show_screen(QUIT_ROUTE)

func shell_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if event.keycode == KEY_TAB and allows_bezel():
		module.show_screen(BEZEL_ROUTE)
	elif event.keycode == KEY_P and event.ctrl_pressed and allows_options():
		module.show_screen(OPTIONS_ROUTE)
	elif event.keycode == KEY_M and event.ctrl_pressed:
		module.toggle_music()
	elif event.keycode == KEY_ESCAPE and allows_quit_question():
		open_quit_question()
	else:
		return false
	return true

func shell_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not allows_bezel() or not module.bezel_button.covers(Vector2i(button.position)):
		return false
	module.show_screen(BEZEL_ROUTE)
	return true

func handle_back() -> void:
	if allows_quit_question():
		open_quit_question()
	else:
		module.go_back()

func on_key_event(event: InputEventKey) -> bool:
	return shell_key(event)

func zone_at(point: Vector2i) -> String:
	return BEZEL_ROUTE if module.bezel_button.covers(point) else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	return shell_pointer(event)
