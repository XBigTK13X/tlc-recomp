extends SubViewportContainer

const SOFT_PIXELS_SHADER = preload("res://script/scene/host/soft_pixels.gdshader")
const SMOOTH_EDGES_SHADER = preload("res://script/scene/host/smooth_edges.gdshader")
const PORTAL_KEYS = [KEY_F10, KEY_F11]

var keys_blocked = false

func set_picture_smoothing(mode: String) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = null
	if mode == Portal.Settings.PICTURE_SMOOTHING_SOFT_PIXELS:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_use_shader(SOFT_PIXELS_SHADER)
	elif mode == Portal.Settings.PICTURE_SMOOTHING_SMOOTH_EDGES:
		_use_shader(SMOOTH_EDGES_SHADER)

func _use_shader(shader: Shader) -> void:
	var shader_material = ShaderMaterial.new()
	shader_material.shader = shader
	material = shader_material

func _propagate_input_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		if keys_blocked:
			return false
		return not (PORTAL_KEYS.has(event.keycode) or PORTAL_KEYS.has(event.physical_keycode))
	return true
