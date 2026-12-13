class_name Rr3PressNotReadyScreen
extends Rr3Screen

const MESSAGE_SPOT = "message"
const BUTTON_SPOT = "button"
const SOUND_SPOT = "sound"
const CLOSE_KEYS = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]

var finished: Array = []
var message_block: TlcTextBlock = null
var sound_control: Rr3CelSprite = null
var closing = false

func _init() -> void:
	freezes_screens_below = true

func enter() -> void:
	finished = Rr3MainMenuRules.finished_stories(module.session)
	_add_scene()
	hotspots.add_rect(MESSAGE_SPOT, Rr3Assets.PRESS_NOT_READY_MESSAGE_RECT)
	hotspots.add_rect(BUTTON_SPOT, Rr3Assets.PRESS_NOT_READY_BUTTON_RECT)
	hotspots.add_rect(SOUND_SPOT, Rr3Assets.MAIN_MENU_SOUND_TOGGLE_RECT)
	stop_sound()
	if module.session.voice_enabled():
		start_script(_say_missing)

func exit() -> void:
	stop_sound()

func message() -> String:
	var lines = [module.ui_text(Rr3Assets.UI_PRESS_NOT_READY_INTRO)]
	for ii in Rr3MainMenuRules.missing_stories(finished):
		lines.append(module.ui_text(Rr3Assets.UI_PRESS_NOT_READY_ACTIVITIES[ii]))
	return "\n".join(lines)

func on_key_event(event: InputEventKey) -> bool:
	_stop_voice()
	if not event.echo and CLOSE_KEYS.has(event.keycode):
		_close()
	return true

func on_pointer(event: InputEventMouse) -> bool:
	if event is InputEventMouseButton and event.pressed:
		_stop_voice()
	return false

func on_hotspot(spot_name: String) -> void:
	if spot_name == SOUND_SPOT:
		module.toggle_sound()
		_show_sound()
	else:
		_close()

func _close() -> void:
	if closing:
		return
	closing = true
	module.close_overlay()

func _say_missing() -> void:
	for key in Rr3MainMenuRules.missing_lines(finished):
		if not await say_line(key):
			return

func _stop_voice() -> void:
	sequence.cancel()
	stop_sound()

func _add_scene() -> void:
	var background = Sprite2D.new()
	background.centered = false
	background.use_parent_material = true
	background.texture = stage.pack.background_texture(Rr3Assets.PRESS_NOT_READY_BACKGROUND)
	add_widget(background)
	add_widget(Rr3CelSprite.create(stage.pack.sheet(Rr3Assets.PRESS_NOT_READY_BUTTON), FIRST_CEL, Rr3Assets.PRESS_NOT_READY_BUTTON_RECT.position))
	sound_control = Rr3CelSprite.create(stage.pack.sheet(Rr3Assets.MAIN_MENU_ACTIVITY_CELS), Rr3Assets.MAIN_MENU_SOUND_ON_CEL, Rr3Assets.MAIN_MENU_SOUND_POSITION)
	_show_sound()
	add_widget(sound_control)
	var box = Rr3Assets.PRESS_NOT_READY_MESSAGE_RECT
	var ink = extreme_ink(stage.pack, Rr3Assets.PRESS_NOT_READY_PALETTE, false)
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(message(), ink, false, true)]
	message_block = TlcTextBlock.create(stage.pack.font(Rr3Assets.FONT), runs, box.size.x, box.position)
	message_block.place(box.position + Vector2i(0, maxi(box.size.y - message_block.text_size().y, 0) / 2))
	add_widget(message_block)

func _show_sound() -> void:
	sound_control.show_cel(Rr3Assets.MAIN_MENU_SOUND_ON_CEL if module.session.sound_enabled() else Rr3Assets.MAIN_MENU_SOUND_OFF_CEL)
