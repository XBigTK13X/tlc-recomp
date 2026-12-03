extends Node2D

const ASEQ_SPRITE_SCENE = preload("res://scene/component/aseq_sprite.tscn")
const POPUP_OVERLAY_SCENE = preload("res://scene/component/popup_overlay.tscn")

var _popup_overlay: CanvasLayer = null
var _play_btn_sprite: Node2D = null

func _ready():
	_build_background()
	_build_title_actors()
	_build_play_button()
	_popup_overlay = POPUP_OVERLAY_SCENE.instantiate()
	add_child(_popup_overlay)
	_popup_overlay.setup("hub")
	SpeechQueue.play_sequence(["RR1_SND:607"])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 601)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_title_actors():
	var rabbit_sprite = _spawn_aseq(610, Vector2(160, 160), false)
	rabbit_sprite.z_index = 2

	var mat_sprite = _spawn_aseq(611, Vector2(0, 0), true, false)
	mat_sprite.z_index = 3

	var copyright_sprite = _spawn_aseq(613, Vector2(61, 358), false)
	copyright_sprite.z_index = 4

func _build_play_button():
	_play_btn_sprite = _spawn_aseq(950, Vector2(400, 350), false)
	_play_btn_sprite.z_index = 5

	var play_button = TextureButton.new()
	play_button.position = Vector2(400, 350)
	play_button.size = Vector2(81, 25)
	play_button.mouse_filter = Control.MOUSE_FILTER_STOP
	play_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(play_button)

	play_button.mouse_entered.connect(func():
		if _play_btn_sprite.get_cel_count() > 1:
			_play_btn_sprite.show_cel(1)
		SpeechQueue.play_if_idle(["RR1_SND:606"])
	)
	play_button.mouse_exited.connect(func():
		_play_btn_sprite.show_cel(0)
	)
	play_button.pressed.connect(_go_sign_in)

func _spawn_aseq(res_id: int, pos: Vector2, play_anim: bool, loop_anim: bool = true) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("RR1_256", res_id):
		sprite_node.set_palette(601)
		if play_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, loop_anim)
		else:
			sprite_node.show_cel(0)
	add_child(sprite_node)
	return sprite_node

func _go_sign_in():
	Scenes.goto(Scenes.SIGN_IN_SCREEN)

func _unhandled_input(event: InputEvent):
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
