extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

enum LaunchStage { TLC_INTRO, WALK_UP, ENTRANCE }

const OP_PLAY_AUDIO = 1
const OP_WAIT_AUDIO = 4
const OP_SLEEP_MS = 5
const OP_RESUME_ACTOR = 8
const OP_WAIT_HOLD = 9
const OP_RESET_ACTOR = 13
const OP_HIDE_ACTOR = 15
const OP_FINISH_STAGE = 16

const STAGE2_SCRIPT = [
	[OP_PLAY_AUDIO, 611, 5, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_WAIT_HOLD, 0, 0, 0],
	[OP_SLEEP_MS, 500, 0, 0],
	[OP_RESUME_ACTOR, 1, 0, 0],
	[OP_WAIT_HOLD, 1, 0, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_FINISH_STAGE, 0, 0, 0],
]

const STAGE3_SCRIPT = [
	[OP_RESUME_ACTOR, 1, 0, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_PLAY_AUDIO, 606, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_PLAY_AUDIO, 607, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_PLAY_AUDIO, 608, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_HIDE_ACTOR, 1, 0, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_PLAY_AUDIO, 609, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_RESUME_ACTOR, 4, 0, 0],
	[OP_PLAY_AUDIO, 600, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_PLAY_AUDIO, 605, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_WAIT_HOLD, 4, 0, 0],
	[OP_RESUME_ACTOR, 4, 0, 0],
	[OP_RESUME_ACTOR, 5, 0, 0],
	[OP_PLAY_AUDIO, 601, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_WAIT_HOLD, 4, 0, 0],
	[OP_PLAY_AUDIO, 602, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_RESUME_ACTOR, 4, 0, 0],
	[OP_PLAY_AUDIO, 603, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_RESUME_ACTOR, 5, 0, 0],
	[OP_PLAY_AUDIO, 604, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_RESET_ACTOR, 5, -1, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_WAIT_HOLD, 0, 0, 0],
	[OP_RESUME_ACTOR, 0, 0, 0],
	[OP_RESUME_ACTOR, 2, 0, 0],
	[OP_PLAY_AUDIO, 610, 5, 0],
	[OP_WAIT_AUDIO, 0, 0, 0],
	[OP_FINISH_STAGE, 0, 0, 0],
]

var _popup_overlay: CanvasLayer = null
var _play_btn_sprite: Node2D = null
var _stage_container: Node2D = null
var _hold_timer: Timer = null
var _current_stage: int = LaunchStage.TLC_INTRO
var _script_actors: Dictionary = {}
var _active_script: Array = []
var _script_pc: int = 0
var _script_running: bool = false
var _sleep_remaining_ms: float = 0.0
var _sleep_active: bool = false

func _ready():
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_popup_overlay.set_screen_palette(601)
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	add_child(_hold_timer)
	_start_tlc_intro()

func _process(delta: float):
	if not _script_running:
		return
	if _sleep_active:
		_sleep_remaining_ms -= delta * 1000.0
		if _sleep_remaining_ms > 0.0:
			return
		_sleep_active = false
		_script_pc += 1
	_step_cutscene_script()

func _clear_stage():
	_script_running = false
	_active_script = []
	_script_pc = 0
	_sleep_active = false
	_sleep_remaining_ms = 0.0
	_script_actors.clear()
	SpeechQueue.stop_audio()
	if _hold_timer != null:
		_hold_timer.stop()
		for conn in _hold_timer.timeout.get_connections():
			_hold_timer.timeout.disconnect(conn.callable)
	if _stage_container != null:
		_stage_container.queue_free()
		_stage_container = null

func _start_cutscene_script(script_steps: Array):
	_active_script = script_steps
	_script_pc = 0
	_sleep_active = false
	_sleep_remaining_ms = 0.0
	_script_running = true
	_step_cutscene_script()

func _step_cutscene_script():
	var safety_count = 0
	while _script_running and _script_pc < _active_script.size() and safety_count < 32:
		safety_count += 1
		var step: Array = _active_script[_script_pc]
		var opcode = int(step[0])
		var arg_a = int(step[1])
		var arg_b = int(step[2])
		match opcode:
			OP_PLAY_AUDIO:
				var clip_key = "RR1_SND:" + str(arg_a)
				var priority_val = maxi(arg_b, 1)
				SpeechQueue.play_speech(clip_key, priority_val)
				_script_pc += 1
			OP_WAIT_AUDIO:
				if SpeechQueue.is_playing():
					return
				_script_pc += 1
			OP_SLEEP_MS:
				_sleep_remaining_ms = float(arg_a)
				_sleep_active = true
				return
			OP_RESUME_ACTOR:
				var actor_node = _script_actors.get(arg_a, null)
				if actor_node != null and is_instance_valid(actor_node):
					if actor_node.get_play_state() == 5 or actor_node.get_play_state() == 2:
						actor_node.visible = true
						actor_node.resume()
					elif actor_node.get_track_count() > 0:
						actor_node.visible = true
						actor_node.play_track(0, false)
				_script_pc += 1
			OP_WAIT_HOLD:
				var wait_actor = _script_actors.get(arg_a, null)
				if wait_actor != null and is_instance_valid(wait_actor):
					var actor_state = wait_actor.get_play_state()
					if actor_state != 5 and actor_state != 0:
						return
				_script_pc += 1
			OP_RESET_ACTOR:
				var reset_actor = _script_actors.get(arg_a, null)
				if reset_actor != null and is_instance_valid(reset_actor):
					reset_actor.stop()
					reset_actor.visible = false
				_script_pc += 1
			OP_HIDE_ACTOR:
				var hide_actor = _script_actors.get(arg_a, null)
				if hide_actor != null and is_instance_valid(hide_actor):
					hide_actor.stop()
					hide_actor.visible = false
				_script_pc += 1
			OP_FINISH_STAGE:
				_script_running = false
				_on_cutscene_stage_finished()
				return
			_:
				_script_pc += 1

func _on_cutscene_stage_finished():
	if _current_stage == LaunchStage.WALK_UP:
		_start_entrance()
	elif _current_stage == LaunchStage.ENTRANCE:
		var side_head = _script_actors.get(2, null)
		if side_head != null and is_instance_valid(side_head):
			side_head.stop()
			side_head.visible = false

func _start_tlc_intro():
	_clear_stage()
	_current_stage = LaunchStage.TLC_INTRO
	_stage_container = Node2D.new()
	add_child(_stage_container)

	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 500)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(background)

	var tlc_sprite = _spawn_aseq(500, Vector2.ZERO, true, false, 500, _stage_container)
	tlc_sprite.z_index = 2
	tlc_sprite.paused_at_hold.connect(func(_event_idx: int):
		if _current_stage != LaunchStage.TLC_INTRO:
			return
		_hold_timer.timeout.connect(func():
			if _current_stage == LaunchStage.TLC_INTRO and is_instance_valid(tlc_sprite):
				tlc_sprite.resume()
		, CONNECT_ONE_SHOT)
		_hold_timer.start(1.0)
	)
	tlc_sprite.sequence_finished.connect(func(_track_idx: int):
		if _current_stage == LaunchStage.TLC_INTRO:
			_start_walk_up()
	)

func _start_walk_up():
	_clear_stage()
	_current_stage = LaunchStage.WALK_UP
	_stage_container = Node2D.new()
	add_child(_stage_container)

	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 600)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(background)

	var factory_sprite = _spawn_aseq(600, Vector2(-64, -48), false, false, 600, _stage_container)
	factory_sprite.z_index = 10
	factory_sprite.visible = false

	var rabbit_walk_sprite = _spawn_aseq(607, Vector2.ZERO, false, false, 600, _stage_container)
	rabbit_walk_sprite.z_index = 11
	rabbit_walk_sprite.visible = false

	_script_actors[0] = factory_sprite
	_script_actors[1] = rabbit_walk_sprite
	_start_cutscene_script(STAGE2_SCRIPT)

func _start_entrance():
	_clear_stage()
	_current_stage = LaunchStage.ENTRANCE
	_popup_overlay.set_screen_palette(601)
	_stage_container = Node2D.new()
	add_child(_stage_container)
	_build_background()
	_build_title_actors()
	_build_play_button()
	_start_cutscene_script(STAGE3_SCRIPT)

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 601)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(background)

func _build_title_actors():
	var rabbit_sprite = _spawn_aseq(610, Vector2.ZERO, true, false, 601, _stage_container)
	rabbit_sprite.z_index = 10

	var rabbit_front_sprite = _spawn_aseq(605, Vector2(198, 173), false, false, 601, _stage_container)
	rabbit_front_sprite.z_index = 11
	rabbit_front_sprite.visible = false

	var rabbit_side_sprite = _spawn_aseq(612, Vector2(198, 160), false, false, 601, _stage_container)
	rabbit_side_sprite.z_index = 12
	rabbit_side_sprite.visible = false

	var mat_sprite = _spawn_aseq(611, Vector2.ZERO, false, false, 601, _stage_container)
	mat_sprite.z_index = 20
	mat_sprite.visible = false

	var mat_talk_sprite = _spawn_aseq(609, Vector2(267, 241), false, false, 601, _stage_container)
	mat_talk_sprite.z_index = 21
	mat_talk_sprite.visible = false

	var copyright_sprite = _spawn_aseq(613, Vector2(61, 358), false, true, 601, _stage_container)
	copyright_sprite.z_index = 25

	_script_actors[0] = rabbit_sprite
	_script_actors[1] = rabbit_front_sprite
	_script_actors[2] = rabbit_side_sprite
	_script_actors[4] = mat_sprite
	_script_actors[5] = mat_talk_sprite

func _build_play_button():
	_play_btn_sprite = _spawn_aseq(950, Vector2(400, 350), false, true, 601, _stage_container)
	_play_btn_sprite.z_index = 30

	var play_button = TextureButton.new()
	play_button.position = Vector2(400, 350)
	play_button.size = Vector2(81, 25)
	play_button.mouse_filter = Control.MOUSE_FILTER_STOP
	play_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stage_container.add_child(play_button)

	play_button.mouse_entered.connect(func():
		if _play_btn_sprite.get_cel_count() > 1:
			_play_btn_sprite.show_cel(1)
	)
	play_button.mouse_exited.connect(func():
		_play_btn_sprite.show_cel(0)
	)
	play_button.pressed.connect(_go_sign_in)

func _spawn_aseq(res_id: int, pos: Vector2, play_anim: bool, loop_anim: bool = true, palette_id: int = 601, parent_node: Node = null) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	var target_parent = parent_node if parent_node != null else self
	target_parent.add_child(sprite_node)
	if sprite_node.load_sheet("RR1_256", res_id):
		sprite_node.set_palette(palette_id)
		if play_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, loop_anim)
		else:
			sprite_node.show_cel(0)
	return sprite_node

func _go_sign_in():
	SpeechQueue.stop_audio()
	Scenes.goto(Scenes.SIGN_IN_SCREEN)

func _unhandled_input(event: InputEvent):
	if _current_stage == LaunchStage.TLC_INTRO:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_start_walk_up()
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_F11:
				GameData.toggle_fullscreen()
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				get_viewport().set_input_as_handled()
				_start_walk_up()
		return

	if _current_stage == LaunchStage.WALK_UP:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_start_entrance()
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_F11:
				GameData.toggle_fullscreen()
			else:
				get_viewport().set_input_as_handled()
				_start_entrance()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if _popup_overlay.is_open():
			if event.keycode == KEY_ESCAPE:
				_popup_overlay.close_popup()
			return
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			_go_sign_in()
		elif event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_ESCAPE:
			_popup_overlay.open_quit()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
