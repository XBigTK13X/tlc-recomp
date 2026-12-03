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
	SpeechQueue.play_sequence(["RR1_SND:300"])

func _build_background():
	var background = TextureRect.new()
	background.texture = GameData.get_background_texture("RR1_256", 500)
	background.size = Vector2(512, 384)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_title_actors():
	var star_twinkle = _spawn_aseq(500, Vector2(0, 0), true)
	star_twinkle.z_index = 1
	var main_intro = _spawn_aseq(600, Vector2(0, 0), true)
	main_intro.z_index = 2
	var actor_configs = [
		{"res_id": 610, "pos": Vector2(0, 0), "loop": true},
		{"res_id": 612, "pos": Vector2(180, 120), "loop": false},
		{"res_id": 611, "pos": Vector2(0, 0), "loop": false},
		{"res_id": 613, "pos": Vector2(61, 358), "loop": false}
	]
	for config in actor_configs:
		_spawn_aseq(int(config["res_id"]), config["pos"], bool(config["loop"]))

func _build_play_button():
	_play_btn_sprite = _spawn_aseq(950, Vector2(400, 350), false)
	_play_btn_sprite.z_index = 5

	var play_area = Area2D.new()
	play_area.position = Vector2(440, 362)
	play_area.input_pickable = true
	add_child(play_area)

	var shape = RectangleShape2D.new()
	shape.size = Vector2(84, 28)
	var collision = CollisionShape2D.new()
	collision.shape = shape
	play_area.add_child(collision)

	play_area.mouse_entered.connect(func():
		if _play_btn_sprite.get_cel_count() > 1:
			_play_btn_sprite.show_cel(1)
		SpeechQueue.play_if_idle(["RR1_SND:606"])
	)
	play_area.mouse_exited.connect(func():
		_play_btn_sprite.show_cel(0)
	)
	play_area.input_event.connect(func(_viewport: Node, event: InputEvent, _shape_idx: int):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_go_sign_in()
		elif event is InputEventScreenTouch and event.pressed:
			_go_sign_in()
	)

func _spawn_aseq(res_id: int, pos: Vector2, loop_anim: bool) -> Node2D:
	var sprite_node = ASEQ_SPRITE_SCENE.instantiate()
	sprite_node.position = pos
	if sprite_node.load_sheet("RR1_256", res_id):
		if loop_anim and sprite_node.get_track_count() > 0:
			sprite_node.play_track(0, true)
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
