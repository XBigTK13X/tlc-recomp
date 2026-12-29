extends Rr2Screen

enum Mode { OPENING_TOUR, TOUR, HELP, GREETING, IDLE_WAIT, IDLE, CHOSEN }

const RABBIT_SPOT = "rabbit"
const MOUSE_SPOT = "mouse"

var mode = Mode.IDLE_WAIT
var rabbit: TlcActor = null
var mouse: TlcActor = null
var highlight: TlcActor = null
var tour: Rr2MainMenuTour = null
var _idle_wait_ticks = 0
var _help_requested = false

func enter() -> void:
	show_scene(Rr2Assets.MAIN_MENU_PALETTE, Rr2Assets.MAIN_MENU_BACKGROUND)
	stage.set_actor_step_milliseconds(Rr2Assets.MAIN_MENU_STEP_MILLISECONDS)
	_add_hotspots()
	rabbit = create_placed_actor(Rr2Assets.MAIN_MENU_RABBIT, Rr2Assets.MAIN_MENU_RABBIT_LAYER, Rr2Assets.MAIN_MENU_RABBIT_POSITION)
	rabbit.play(Rr2Assets.SheetTrack.FIRST)
	_show_card()
	match Rr2MainMenuRules.entry_mode(module.menu_tour_heard, module.menu_visited):
		Rr2MainMenuRules.EntryMode.TOUR:
			mode = Mode.OPENING_TOUR
		Rr2MainMenuRules.EntryMode.GREETING:
			_start_greeting()
		Rr2MainMenuRules.EntryMode.SILENT:
			_start_idle_wait()
	rabbit.step()

func exit() -> void:
	stop_sound()
	module.menu_visited = true
	stage.set_actor_step_ticks(1)

func play_help() -> void:
	_help_requested = true

func on_tick() -> void:
	if not is_top_screen() or mode == Mode.CHOSEN:
		return
	if _help_requested:
		_help_requested = false
		_start_script(Mode.HELP, Rr2MainMenuRules.HELP_STEPS)
	match mode:
		Mode.OPENING_TOUR:
			module.menu_tour_heard = true
			_start_script(Mode.TOUR, Rr2MainMenuRules.TOUR_STEPS)
			_advance_script()
		Mode.TOUR, Mode.HELP:
			_advance_script()
		Mode.GREETING:
			if rabbit.state == TlcActor.ActorState.HELD:
				stop_sound()
				rabbit.play(Rr2Assets.SheetTrack.FIRST)
				_start_idle_wait()
		Mode.IDLE_WAIT:
			_idle_wait_ticks -= 1
			if _idle_wait_ticks <= 0:
				_show_card()
				mode = Mode.IDLE
				_play_ambience()
		Mode.IDLE:
			_play_ambience()

func options_spot() -> String:
	return MOUSE_SPOT

func can_toggle_options() -> bool:
	return super() and mode != Mode.CHOSEN

func on_hotspot(spot_name: String) -> void:
	if mode == Mode.CHOSEN:
		return
	if spot_name == RABBIT_SPOT:
		module.menu_tour_heard = true
		_start_script(Mode.TOUR, Rr2MainMenuRules.TOUR_STEPS)
	elif spot_name == MOUSE_SPOT:
		_open_control_panel()
	elif Rr2MainMenuRules.activity_for_spot(spot_name) != "":
		_choose(Rr2MainMenuRules.activity_for_spot(spot_name))

func on_key(keycode: Key) -> void:
	if keycode != KEY_ESCAPE:
		return
	if mode == Mode.CHOSEN:
		module.show_main_menu()
	else:
		module.open_quit_dialog()

func _add_hotspots() -> void:
	hotspots.add_rect(RABBIT_SPOT, Rr2Assets.MAIN_MENU_RABBIT_SPOT)
	for ii in Rr2Session.ACTIVITIES.size():
		hotspots.add_rect(Rr2Session.ACTIVITIES[ii], Rr2Assets.MAIN_MENU_ACTIVITY_SPOTS[ii])
		hotspots.bind_key(Rr2MainMenuRules.ACTIVITY_KEYS[ii], Rr2Session.ACTIVITIES[ii])
	hotspots.add_rect(MOUSE_SPOT, Rr2Assets.MAIN_MENU_CONTROL_PANEL_SPOT)

func _choose(activity: String) -> void:
	stop_sound()
	mode = Mode.CHOSEN
	hotspots.clear()
	module.show_train_ride(activity)

func _open_control_panel() -> void:
	_leave_script()
	rabbit.play(Rr2Assets.SheetTrack.FIRST)
	_show_card()
	mode = Mode.IDLE_WAIT
	_idle_wait_ticks = 0
	module.open_control_panel()

func _leave_script() -> void:
	stop_sound()
	tour = null
	_show_highlight(Rr2MainMenuRules.NO_SIGN)

func _start_script(script_mode: Mode, steps: Array) -> void:
	_leave_script()
	mode = script_mode
	tour = Rr2MainMenuTour.create(steps)

func _advance_script() -> void:
	var channel = sound_channel()
	if channel != null and channel.is_playing():
		return
	if tour.is_over():
		_finish_script()
		return
	var step = tour.next_step()
	if step.is_empty():
		return
	if step.rabbit != Rr2MainMenuRules.KEEP:
		rabbit.play(step.rabbit)
	if step.mouse != Rr2MainMenuRules.KEEP:
		_show_talking_mouse(step.mouse)
	_show_highlight(step.sign)
	start_line(step.line)

func _finish_script() -> void:
	if mode == Mode.TOUR:
		rabbit.play(Rr2Assets.SheetTrack.FIRST)
		_show_talking_mouse(Rr2Assets.SheetTrack.FIRST)
	else:
		_show_card()
	tour = null
	_start_idle_wait()

func _start_greeting() -> void:
	mode = Mode.GREETING
	rabbit.play(Rr2MainMenuRules.GREETING_RABBIT_TRACK)
	start_line(Rr2Assets.MAIN_MENU_GREETING_SPEECH)

func _start_idle_wait() -> void:
	mode = Mode.IDLE_WAIT
	_idle_wait_ticks = ceili(float(Rr2Assets.MAIN_MENU_IDLE_WAIT_MILLISECONDS) / TlcSequence.MILLISECONDS_PER_TICK)

func _play_ambience() -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null or channel.is_playing() or channel.is_category_muted(TlcSoundChannel.Category.EFFECT):
		return
	channel.play(Rr2Assets.MAIN_MENU_IDLE_SOUNDS[module.menu_idle_sound_index], Rr2Assets.MAIN_MENU_PRIORITY, TlcSoundChannel.Category.EFFECT)
	module.menu_idle_sound_index = (module.menu_idle_sound_index + 1) % Rr2Assets.MAIN_MENU_IDLE_SOUNDS.size()
	rabbit.play(rabbit.track_index)

func _show_card() -> void:
	if mouse != null and mouse.sheet.key == Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE:
		return
	_replace_mouse(Rr2Assets.MAIN_MENU_CONTROL_PANEL_MOUSE)
	mouse.show_still(Rr2Assets.SheetTrack.FIRST)
	mouse.step()

func _show_talking_mouse(track_index: int) -> void:
	if mouse == null or mouse.sheet.key != Rr2Assets.MAIN_MENU_MOUSE:
		_replace_mouse(Rr2Assets.MAIN_MENU_MOUSE)
	mouse.play(track_index)
	mouse.step()

func _replace_mouse(sheet_key: String) -> void:
	release_actor(mouse)
	mouse = create_placed_actor(sheet_key, Rr2Assets.MAIN_MENU_MOUSE_LAYER, Rr2Assets.MAIN_MENU_MOUSE_POSITION)

func _show_highlight(sign_index: int) -> void:
	release_actor(highlight)
	highlight = null
	if sign_index == Rr2MainMenuRules.NO_SIGN:
		return
	highlight = create_still_actor(Rr2Assets.MAIN_MENU_SIGNS[sign_index], Rr2Assets.MAIN_MENU_SIGN_LAYER, Rr2Assets.MAIN_MENU_SIGN_POSITION)
	highlight.step()
