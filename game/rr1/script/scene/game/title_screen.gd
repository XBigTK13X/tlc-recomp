extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

enum LaunchStage { TLC_INTRO, WALK_UP, ENTRANCE }

var _popup_overlay: CanvasLayer = null
var _play_btn_sprite: Node2D = null
var _stage_container: Node2D = null
var _hold_timer: Timer = null
var _current_stage: int = LaunchStage.TLC_INTRO

func _ready():
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	add_child(_hold_timer)
	_start_tlc_intro()

func _clear_stage():
	if _hold_timer != null:
		_hold_timer.stop()
		for conn in _hold_timer.timeout.get_connections():
			_hold_timer.timeout.disconnect(conn.callable)
	if _stage_container != null:
		_stage_container.queue_free()
		_stage_container = null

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
	tlc_sprite.sequence_finished.connect(func(_track_idx: int):
		if _current_stage != LaunchStage.TLC_INTRO:
			return
		_hold_timer.timeout.connect(_start_walk_up, CONNECT_ONE_SHOT)
		_hold_timer.start(1.0)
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

	var factory_sprite = _spawn_aseq(600, Vector2.ZERO, true, false, 600, _stage_container)
	factory_sprite.z_index = 1

	var rabbit_walk_sprite = _spawn_aseq(607, Vector2.ZERO, true, false, 600, _stage_container)
	rabbit_walk_sprite.z_index = 2

	SpeechQueue.play_sequence(["RR1_SND:605"])

	factory_sprite.sequence_finished.connect(func(_track_idx: int):
		if _current_stage == LaunchStage.WALK_UP:
			_start_entrance()
	)

func _start_entrance():
	_clear_stage()
	_current_stage = LaunchStage.ENTRANCE
	_stage_container = Node2D.new()
	add_child(_stage_container)
	_build_background()
	_build_title_actors()
	_build_play_button()
	SpeechQueue.play_sequence(["RR1_SND:607"])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 601)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(background)

func _build_title_actors():
	var rabbit_sprite = _spawn_aseq(610, Vector2.ZERO, true, true, 601, _stage_container)
	rabbit_sprite.z_index = 2

	var mat_sprite = _spawn_aseq(611, Vector2(0, 0), true, false, 601, _stage_container)
	mat_sprite.z_index = 3

	var copyright_sprite = _spawn_aseq(613, Vector2(61, 358), false, true, 601, _stage_container)
	copyright_sprite.z_index = 4

func _build_play_button():
	_play_btn_sprite = _spawn_aseq(950, Vector2(400, 350), false, true, 601, _stage_container)
	_play_btn_sprite.z_index = 5

	var play_button = TextureButton.new()
	play_button.position = Vector2(400, 350)
	play_button.size = Vector2(81, 25)
	play_button.mouse_filter = Control.MOUSE_FILTER_STOP
	play_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stage_container.add_child(play_button)

	play_button.mouse_entered.connect(func():
		if _play_btn_sprite.get_cel_count() > 1:
			_play_btn_sprite.show_cel(1)
		SpeechQueue.play_if_idle(["RR1_SND:606"])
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
	Scenes.goto(Scenes.SIGN_IN_SCREEN)

func _unhandled_input(event: InputEvent):
	if _current_stage == LaunchStage.TLC_INTRO:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_start_walk_up()
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_F11:
				GameData.toggle_fullscreen()
			elif event.keycode in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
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
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_go_sign_in()
		elif event.keycode == KEY_F1:
			_popup_overlay.open_help()
		elif event.keycode == KEY_ESCAPE:
			if _popup_overlay.is_open():
				_popup_overlay.close_popup()
			else:
				_popup_overlay.open_quit()
		elif event.keycode == KEY_F11:
			GameData.toggle_fullscreen()
