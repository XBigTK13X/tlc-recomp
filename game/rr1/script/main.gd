extends Control

const GAME_WIDTH := 512
const GAME_HEIGHT := 384
const RETAIL_DLLS := [
	"RR1_256.DLL",
	"RR1_SND.DLL",
	"MATCH256.DLL",
	"MATCH.DLL",
	"SORT256.DLL",
	"SORT.DLL",
	"LABEL256.DLL",
	"LABEL.DLL",
	"TRAIN256.DLL",
	"TRAIN.DLL",
	"POPUP256.DLL",
	"POPUP.DLL",
	"FONT.DAT",
]

@onready var display_rect: TextureRect = $Display
@onready var audio_player: AudioStreamPlayer = $Audio
@onready var runtime: RR1Runtime = $Runtime

var running := false


func _ready() -> void:
	runtime.set_audio_player(audio_player)
	var data_dir := _resolve_data_dir()
	var save_dir := ProjectSettings.globalize_path("user://")
	_preload_bundled_dlls()
	running = runtime.start_game(data_dir, save_dir)
	if not running:
		push_error("Failed to start RR1Runtime with data_dir=" + data_dir)
		return
	display_rect.texture = runtime.get_framebuffer_texture()
	var mat := display_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("palette_tex", runtime.get_palette_texture())


func _preload_bundled_dlls() -> void:
	for dll_name: String in RETAIL_DLLS:
		var res_path: String = "res://assets/retail/" + dll_name
		if FileAccess.file_exists(res_path):
			var raw_bytes := FileAccess.get_file_as_bytes(res_path)
			if not raw_bytes.is_empty():
				runtime.register_dll_bytes(dll_name, raw_bytes)


func _resolve_data_dir() -> String:
	var candidates := [
		ProjectSettings.globalize_path("res://../../airef/games/rr1d/RR1CDWIN"),
		ProjectSettings.globalize_path("res://assets/retail"),
		OS.get_executable_path().get_base_dir().path_join("RR1CDWIN"),
	]
	for cand: String in candidates:
		if DirAccess.dir_exists_absolute(cand):
			return cand
	return candidates[0]


func _process(delta: float) -> void:
	if not running:
		return
	var delta_ms := int(clampf(delta * 1000.0, 1.0, 100.0))
	runtime.step_frame(delta_ms)
	if runtime.is_quit_requested():
		get_tree().quit()


func _viewport_to_game(pos: Vector2) -> Vector2i:
	var rect_size := display_rect.size
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		return Vector2i(-1, -1)
	var scale_val := minf(rect_size.x / float(GAME_WIDTH), rect_size.y / float(GAME_HEIGHT))
	var draw_w := float(GAME_WIDTH) * scale_val
	var draw_h := float(GAME_HEIGHT) * scale_val
	var off_x := (rect_size.x - draw_w) * 0.5
	var off_y := (rect_size.y - draw_h) * 0.5
	var gx := int(floor((pos.x - off_x) / scale_val))
	var gy := int(floor((pos.y - off_y) / scale_val))
	return Vector2i(clampi(gx, 0, GAME_WIDTH - 1), clampi(gy, 0, GAME_HEIGHT - 1))


func _input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseMotion:
		var mpos := _viewport_to_game(event.position)
		if mpos.x >= 0:
			runtime.push_mouse_move(mpos.x, mpos.y)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var bpos := _viewport_to_game(event.position)
			if bpos.x >= 0:
				runtime.push_mouse_button(bpos.x, bpos.y, event.pressed)
	elif event is InputEventScreenTouch:
		var tpos := _viewport_to_game(event.position)
		if tpos.x >= 0:
			runtime.push_mouse_move(tpos.x, tpos.y)
			runtime.push_mouse_button(tpos.x, tpos.y, event.pressed)
	elif event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_F11:
			var mode := DisplayServer.window_get_mode()
			if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		var win_vk: int = _godot_key_to_vk(event.keycode)
		var char_code: int = int(event.unicode) if event.pressed else 0
		if win_vk != 0 or char_code != 0:
			runtime.push_key(win_vk, event.pressed, char_code)


func _godot_key_to_vk(keycode: Key) -> int:
	if keycode >= KEY_A and keycode <= KEY_Z:
		return 0x41 + (keycode - KEY_A)
	if keycode >= KEY_0 and keycode <= KEY_9:
		return 0x30 + (keycode - KEY_0)
	match keycode:
		KEY_BACKSPACE:
			return 0x08
		KEY_TAB:
			return 0x09
		KEY_ENTER, KEY_KP_ENTER:
			return 0x0D
		KEY_ESCAPE:
			return 0x1B
		KEY_SPACE:
			return 0x20
		KEY_LEFT:
			return 0x25
		KEY_UP:
			return 0x26
		KEY_RIGHT:
			return 0x27
		KEY_DOWN:
			return 0x28
		KEY_DELETE:
			return 0x2E
		KEY_F1:
			return 0x70
		KEY_F2:
			return 0x71
		_:
			return 0
