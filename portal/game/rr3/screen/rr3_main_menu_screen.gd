class_name Rr3MainMenuScreen
extends Rr3Screen

const ACTIVITY_SPOT_PREFIX = "activity"
const EXIT_SPOT = "exit"
const SOUND_SPOT = "sound"
const ANIMATION_LAYER = 1
const EFFECT_PRIORITY = 4

var finished: Array = []
var finished_marks: Dictionary = {}
var pick_cels: Array[Rr3CelSprite] = []
var exit_control: Rr3CelSprite = null
var sound_control: Rr3CelSprite = null
var press_animation: TlcActor = null
var picked = -1
var leaving = false
var _prompting = false
var _picked_ticks = 0
var _leave_ticks = 0
var _animation_ticks = 0
var _previous_step_milliseconds = TlcSequence.MILLISECONDS_PER_TICK

func enter() -> void:
	show_scene(Rr3Assets.MAIN_MENU_PALETTE, Rr3Assets.MAIN_MENU_BACKGROUND)
	finished = Rr3MainMenuRules.finished_stories(module.session)
	_add_cels()
	_add_hotspots()
	add_options_button()
	_previous_step_milliseconds = stage.actor_step_milliseconds
	if Rr3MainMenuRules.press_ready(finished):
		_add_press_animation()
	module.host.use_music_player().play(Rr3Assets.MAIN_MENU_MUSIC, true)
	if module.session.voice_enabled():
		start_line(Rr3Assets.MAIN_MENU_PROMPT_SOUND)
		_prompting = true

func exit() -> void:
	stop_sound()
	module.host.use_music_player().stop()
	stage.set_actor_step_milliseconds(_previous_step_milliseconds)

func options_screen_name() -> String:
	return Rr3OptionsRules.MAIN_MENU

func asks_on_back() -> bool:
	return true

func ask_to_leave() -> void:
	if _is_busy():
		return
	_end_prompt()
	exit_control.show_cel(Rr3Assets.MAIN_MENU_EXIT_PRESSED_CEL)
	module.ask_to_exit(func(): exit_control.show_cel(Rr3Assets.MAIN_MENU_EXIT_CEL))

func on_tick() -> void:
	sound_control.show_cel(Rr3Assets.MAIN_MENU_SOUND_ON_CEL if module.session.sound_enabled() else Rr3Assets.MAIN_MENU_SOUND_OFF_CEL)
	if _animation_ticks > 0:
		_animation_ticks -= 1
		if _animation_ticks == 0:
			press_animation.play(Rr3Assets.SheetTrack.FIRST)
	if _picked_ticks > 0:
		_picked_ticks -= 1
		if _picked_ticks == 0:
			_finish_pick()
	elif _leave_ticks > 0:
		_leave_ticks -= 1
		if _leave_ticks == 0:
			module.show_activity(Rr3MainMenuRules.pick(picked, finished))

func on_key_event(_event: InputEventKey) -> bool:
	if _is_busy():
		return true
	_end_prompt()
	return false

func on_pointer(event: InputEventMouse) -> bool:
	if _is_busy():
		return true
	if event is InputEventMouseButton and event.pressed:
		_end_prompt()
	return false

func can_toggle_options() -> bool:
	return super() and not _is_busy()

func on_hotspot(spot_name: String) -> void:
	if _is_busy():
		return
	_end_prompt()
	match spot_name:
		EXIT_SPOT:
			ask_to_leave()
		SOUND_SPOT:
			module.toggle_sound()
			sound_control.show_cel(Rr3Assets.MAIN_MENU_SOUND_ON_CEL if module.session.sound_enabled() else Rr3Assets.MAIN_MENU_SOUND_OFF_CEL)
		OPTIONS_SPOT:
			module.open_options()
		_:
			_pick(spot_name.trim_prefix(ACTIVITY_SPOT_PREFIX).to_int())

func _is_busy() -> bool:
	return leaving or picked >= 0

func _pick(index: int) -> void:
	picked = index
	_picked_ticks = _ticks(Rr3Assets.MAIN_MENU_PICKED_MILLISECONDS)
	pick_cels[index].show_cel(Rr3Assets.MAIN_MENU_PICKED_CEL + index)
	pick_cels[index].visible = true
	var key = module.bank_sound(Rr3Assets.MAIN_MENU_BANK, Rr3Assets.MAIN_MENU_PICK_BANK_INDEX)
	if key != "":
		sound_channel().play(key, LINE_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _finish_pick() -> void:
	pick_cels[picked].show_cel(Rr3Assets.MAIN_MENU_REST_CEL + picked)
	if Rr3MainMenuRules.pick(picked, finished) == Rr3MainMenuRules.NOT_READY:
		picked = -1
		module.open_press_not_ready()
		return
	leaving = true
	_leave_ticks = _ticks(Rr3Assets.MAIN_MENU_LEAVE_MILLISECONDS)

func _add_cels() -> void:
	var sheet = stage.pack.sheet(Rr3Assets.MAIN_MENU_ACTIVITY_CELS)
	for ii in Rr3Session.ACTIVITIES.size():
		if finished[ii]:
			var mark = Rr3CelSprite.create(sheet, Rr3Assets.MAIN_MENU_FINISHED_CEL + ii, Rr3Assets.MAIN_MENU_FINISHED_POSITIONS[ii])
			add_widget(mark)
			finished_marks[ii] = mark
	for ii in Rr3Assets.MAIN_MENU_CEL_POSITIONS.size():
		var cel_sprite = Rr3CelSprite.create(sheet, Rr3Assets.MAIN_MENU_REST_CEL + ii, Rr3Assets.MAIN_MENU_CEL_POSITIONS[ii])
		cel_sprite.visible = false
		add_widget(cel_sprite)
		pick_cels.append(cel_sprite)
	exit_control = Rr3CelSprite.create(sheet, Rr3Assets.MAIN_MENU_EXIT_CEL, Rr3Assets.MAIN_MENU_EXIT_POSITION)
	add_widget(exit_control)
	var sound_cel = Rr3Assets.MAIN_MENU_SOUND_ON_CEL if module.session.sound_enabled() else Rr3Assets.MAIN_MENU_SOUND_OFF_CEL
	sound_control = Rr3CelSprite.create(sheet, sound_cel, Rr3Assets.MAIN_MENU_SOUND_POSITION)
	add_widget(sound_control)

func _add_hotspots() -> void:
	for ii in Rr3Assets.MAIN_MENU_ACTIVITY_RECTS.size():
		var spot_name = ACTIVITY_SPOT_PREFIX + str(ii)
		hotspots.add_rect(spot_name, Rr3Assets.MAIN_MENU_ACTIVITY_RECTS[ii])
		hotspots.bind_key(Rr3MainMenuRules.PICK_KEYS[ii], spot_name)
	hotspots.add_rect(EXIT_SPOT, Rr3Assets.MAIN_MENU_EXIT_RECT)
	hotspots.bind_key(KEY_ESCAPE, EXIT_SPOT)
	hotspots.add_rect(SOUND_SPOT, Rr3Assets.MAIN_MENU_SOUND_TOGGLE_RECT)

func _add_press_animation() -> void:
	press_animation = create_actor(Rr3Assets.MAIN_MENU_ANIMATION, ANIMATION_LAYER)
	press_animation.screen_callback.connect(_on_animation_sound)
	stage.set_actor_step_milliseconds(Rr3Assets.MAIN_MENU_PRESS_STEP_MILLISECONDS)
	_animation_ticks = _ticks(Rr3Assets.MAIN_MENU_PRESS_DELAY_MILLISECONDS)

func _on_animation_sound(code: int, event: TlcAnimationEvent) -> void:
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	var key = module.bank_sound(Rr3Assets.MAIN_MENU_BANK, event.offset_x)
	if key != "":
		sound_channel().play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _end_prompt() -> void:
	if _prompting:
		_prompting = false
		if sound_channel().is_playing_key(Rr3Assets.MAIN_MENU_PROMPT_SOUND):
			stop_sound()

static func _ticks(milliseconds: int) -> int:
	return ceili(float(milliseconds) / TlcSequence.MILLISECONDS_PER_TICK)
