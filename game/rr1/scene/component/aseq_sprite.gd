extends Node2D

signal track_finished(track_index: int)
signal sequence_finished(track_index: int)
signal event_stepped(event_index: int, event_data: Dictionary)
signal audio_triggered(audio_id: int)
signal custom_command(cmd_id: int, val_x: int, val_y: int, flags: int)
signal paused_at_hold(event_index: int)

const PALETTE_SHADER_CODE = "shader_type canvas_item;
uniform sampler2D palette_tex : filter_nearest;

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (texel.a < 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		float idx = floor(texel.r * 255.0 + 0.5);
		COLOR = texture(palette_tex, vec2((idx + 0.5) / 256.0, 0.5));
	}
}
"

@export var default_fps: float = 10.0
@export var auto_play_audio: bool = true
@export var pause_on_hold: bool = true
@export var target_palette_id: int = 0

var cel_textures: Array[Texture2D] = []
var sheet_manifest: Dictionary = {}
var current_source: String = ""
var current_res_id: int = 0

var play_state: int = 0
var resume_event_index: int = 0
var loop_done_count: int = 0
var waiting_audio_id: int = 0

var _cel_sprite: Sprite2D = null
var _cel_sprites: Array[Sprite2D] = []
var _tracks: Array = []
var _active_track_index: int = 0
var _active_event_index: int = 0
var _is_looping: bool = false
var _current_event: Dictionary = {}
var _base_offset: Vector2 = Vector2.ZERO
var _saved_label: int = 0
var _loop_start_index: int = 0
var _repeat_count: int = 0
var _actor_flag: int = 0
var _linked_actor: Node2D = null
var _palette_material: ShaderMaterial = null
var _using_index_textures: bool = false

func _ensure_base_sprite():
	if _cel_sprite == null:
		_cel_sprite = get_node_or_null("CelSprite")
		if _cel_sprite == null:
			_cel_sprite = Sprite2D.new()
			_cel_sprite.name = "CelSprite"
			_cel_sprite.centered = false
			add_child(_cel_sprite)
	if _cel_sprites.is_empty():
		_cel_sprites = [_cel_sprite]
	elif not _cel_sprites.has(_cel_sprite):
		_cel_sprites.insert(0, _cel_sprite)

func _ready():
	_ensure_base_sprite()
	_apply_palette_material()
	if not GameData.aseq_tick.is_connected(_on_tick_timeout):
		GameData.aseq_tick.connect(_on_tick_timeout)

func get_play_state() -> int:
	return play_state

func load_sheet(source_name: String, res_id: int) -> bool:
	_ensure_base_sprite()
	stop()
	current_source = source_name
	current_res_id = res_id
	sheet_manifest = GameData.get_sprite_manifest(source_name, res_id)
	var index_textures = GameData.get_sprite_cel_index_textures(source_name, res_id)
	if not index_textures.is_empty():
		cel_textures = index_textures
		_using_index_textures = true
	else:
		cel_textures = GameData.get_sprite_cel_textures(source_name, res_id)
		_using_index_textures = false
	_tracks = sheet_manifest.get("tracks", [])
	_active_track_index = 0
	_active_event_index = 0
	_current_event = {}
	_base_offset = Vector2.ZERO
	_hide_extra_sprites(0)
	if not cel_textures.is_empty() and _cel_sprite != null:
		_cel_sprite.visible = true
		_cel_sprite.texture = cel_textures[0]
		_cel_sprite.position = Vector2.ZERO
	elif _cel_sprite != null:
		_cel_sprite.texture = null
	_apply_palette_material()
	return not sheet_manifest.is_empty()

func get_track_count() -> int:
	return _tracks.size()

func get_cel_count() -> int:
	return cel_textures.size()

func get_current_event() -> Dictionary:
	return _current_event

func get_active_event_index() -> int:
	return _active_event_index

func show_cel(cel_index: int):
	_ensure_base_sprite()
	_hide_extra_sprites(1)
	if _cel_sprite == null:
		return
	if cel_index >= 0 and cel_index < cel_textures.size():
		visible = true
		_cel_sprite.visible = true
		_cel_sprite.texture = cel_textures[cel_index]
		_cel_sprite.position = Vector2.ZERO

func set_fps(fps_value: float):
	default_fps = maxf(fps_value, 1.0)

func play_track(track_index: int, loop: bool = false, _fps_override: float = -1.0):
	if track_index < 0 or track_index >= _tracks.size():
		return
	visible = true
	_active_track_index = track_index
	_active_event_index = 0
	resume_event_index = 0
	_is_looping = loop
	play_state = 3
	loop_done_count = 0
	_base_offset = Vector2.ZERO
	_saved_label = 0
	_loop_start_index = 0
	_repeat_count = 0
	waiting_audio_id = 0
	_actor_flag = 0
	var events = _get_track_events(_active_track_index)
	if events.is_empty():
		play_state = 0
		track_finished.emit(_active_track_index)
		sequence_finished.emit(_active_track_index)
		return
	_step_track(events)

func resume():
	if play_state != 5 and play_state != 2:
		return
	_active_event_index = resume_event_index
	play_state = 3
	var events = _get_track_events(_active_track_index)
	if not events.is_empty():
		_step_track(events)

func stop():
	play_state = 0
	waiting_audio_id = 0

func set_linked_actor(actor_node: Node2D):
	_linked_actor = actor_node

func _get_track_events(track_index: int) -> Array:
	if track_index < 0 or track_index >= _tracks.size():
		return []
	var track_entry = _tracks[track_index]
	if track_entry is Dictionary:
		return track_entry.get("events", [])
	if track_entry is Array:
		return track_entry
	return []

func set_palette(palette_id: int):
	target_palette_id = palette_id
	_apply_palette_material()

func _apply_palette_material():
	if not _using_index_textures:
		_palette_material = null
		for sprite_node in _cel_sprites:
			sprite_node.material = null
		return
	var effective_pal_id = target_palette_id if target_palette_id > 0 else int(sheet_manifest.get("palette_id", 0))
	if effective_pal_id <= 0:
		_palette_material = null
		for sprite_node in _cel_sprites:
			sprite_node.material = null
		return
	var pal_tex = GameData.get_palette_texture(effective_pal_id)
	if pal_tex == null:
		return
	if _palette_material == null:
		var shader = Shader.new()
		shader.code = PALETTE_SHADER_CODE
		_palette_material = ShaderMaterial.new()
		_palette_material.shader = shader
	_palette_material.set_shader_parameter("palette_tex", pal_tex)
	for sprite_node in _cel_sprites:
		sprite_node.material = _palette_material

func _ensure_sprite_slot(slot_index: int) -> Sprite2D:
	while _cel_sprites.size() <= slot_index:
		var extra_sprite = Sprite2D.new()
		extra_sprite.name = "CelSprite_" + str(_cel_sprites.size())
		extra_sprite.centered = false
		if _palette_material != null:
			extra_sprite.material = _palette_material
		add_child(extra_sprite)
		_cel_sprites.append(extra_sprite)
	return _cel_sprites[slot_index]

func _hide_extra_sprites(active_count: int):
	for sprite_idx in range(_cel_sprites.size()):
		if sprite_idx >= active_count:
			_cel_sprites[sprite_idx].visible = false

func _step_track(events: Array):
	var composite_count = 1
	var hold_event_index = -1
	var safety_steps = 0
	while safety_steps < 64:
		safety_steps += 1
		if _active_event_index < 0 or _active_event_index >= events.size():
			play_state = 0
			loop_done_count = 1
			_active_event_index = 0
			visible = false
			track_finished.emit(_active_track_index)
			sequence_finished.emit(_active_track_index)
			return
		var event_data: Dictionary = events[_active_event_index]
		var cel_or_cmd = int(event_data.get("cel_or_cmd", 0))
		var val_x = int(event_data.get("x", 0))
		var val_y = int(event_data.get("y", 0))
		var flags_val = int(event_data.get("flags", 0))
		if cel_or_cmd >= 0:
			var drawn_count = 0
			for sub_idx in range(composite_count):
				if _active_event_index + sub_idx >= events.size():
					break
				var sub_event: Dictionary = events[_active_event_index + sub_idx]
				var sub_cel = int(sub_event.get("cel_or_cmd", -1))
				if sub_cel < 0:
					break
				var sprite_slot = _ensure_sprite_slot(drawn_count)
				sprite_slot.position = _base_offset + Vector2(float(sub_event.get("x", 0)), float(sub_event.get("y", 0)))
				if sub_cel < cel_textures.size():
					sprite_slot.texture = cel_textures[sub_cel]
					sprite_slot.visible = true
				else:
					sprite_slot.visible = false
				drawn_count += 1
			_hide_extra_sprites(drawn_count)
			_current_event = event_data
			event_stepped.emit(_active_event_index, event_data)
			_active_event_index += maxi(drawn_count, 1)
			if hold_event_index >= 0:
				resume_event_index = _active_event_index
				_active_event_index = hold_event_index
				paused_at_hold.emit(hold_event_index)
			return
		match cel_or_cmd:
			-1:
				play_state = 0
				loop_done_count = 1
				_active_event_index = 0
				visible = false
				track_finished.emit(_active_track_index)
				sequence_finished.emit(_active_track_index)
				return
			-2:
				loop_done_count += 1
				_active_event_index = 0
			-3:
				composite_count = val_x
				_active_event_index += 1
			-4:
				play_state = 5
				hold_event_index = _active_event_index
				_active_event_index += 1
			-5:
				var found_idx = _find_last_label_index(events, val_x)
				if found_idx >= 0:
					_active_event_index = found_idx
				else:
					return
			-6:
				if val_x >= 0:
					_base_offset.x = float(val_x)
				if val_y >= 0:
					_base_offset.y = float(val_y)
				_active_event_index += 1
			-7:
				_saved_label = val_x
				_loop_start_index = _active_event_index + 1
				_active_event_index += 1
			-8:
				_base_offset.x += float(val_x)
				_active_event_index += 1
			-9:
				_base_offset.y += float(val_x)
				_active_event_index += 1
			-10:
				if val_x == 1 and _tracks.size() > 0:
					_active_track_index = randi() % _tracks.size()
					_active_event_index = 0
					events = _get_track_events(_active_track_index)
					continue
				elif val_x == 3 and val_y >= 0 and val_y < _tracks.size():
					_active_track_index = val_y
					_active_event_index = 0
					events = _get_track_events(_active_track_index)
					continue
				elif val_x == 4 and _tracks.size() > 0:
					var target_tr = randi() % maxi(flags_val, 1)
					if target_tr < _tracks.size():
						_active_track_index = target_tr
						_active_event_index = 0
						events = _get_track_events(_active_track_index)
						continue
				_active_event_index += 1
			-11:
				if play_state == 3:
					_trigger_embedded_audio(val_x)
					waiting_audio_id = val_x
				_active_event_index += 1
			-12:
				_active_event_index += 1
				return
			-13:
				resume()
				return
			-14:
				visible = false
				play_state = 0
				_active_event_index += 1
				track_finished.emit(_active_track_index)
				sequence_finished.emit(_active_track_index)
				return
			-15:
				_active_event_index += 1
			-16:
				_active_event_index = 0
				play_state = 2
				return
			-17:
				if _linked_actor != null:
					_linked_actor.position = position + _base_offset + Vector2(float(val_x), float(val_y))
				_active_event_index += 1
			-18:
				_actor_flag = 2
				_active_event_index += 1
			-19:
				_repeat_count = val_x
				_active_event_index += 1
			-20:
				_repeat_count -= 1
				if _repeat_count != 0:
					_active_event_index = _loop_start_index
				else:
					_active_event_index += 1
			-21:
				SpeechQueue.stop_audio()
				_active_event_index += 1
			_:
				if cel_or_cmd < -499:
					custom_command.emit(cel_or_cmd, val_x, val_y, flags_val)
				_active_event_index += 1

func _find_last_label_index(events: Array, target_label: int) -> int:
	var last_idx = -1
	for event_idx in range(events.size()):
		var evt: Dictionary = events[event_idx]
		var cmd = int(evt.get("cel_or_cmd", 0))
		if cmd == -1:
			break
		if cmd == -7 or int(evt.get("x", 0)) == target_label:
			last_idx = event_idx
	return last_idx

func _trigger_embedded_audio(audio_id: int):
	audio_triggered.emit(audio_id)
	if auto_play_audio and audio_id > 0:
		var source_prefix = _map_sprite_source_to_audio_source(current_source)
		if not source_prefix.is_empty():
			var clip_key = source_prefix + ":" + str(audio_id)
			if GameData.get_audio_stream(clip_key) != null:
				SpeechQueue.play_sfx(clip_key, 1)
				return
		if GameData.get_audio_stream(audio_id) != null:
			SpeechQueue.play_sfx(audio_id, 1)

func _map_sprite_source_to_audio_source(sprite_source: String) -> String:
	match sprite_source:
		"RR1_256":
			return "RR1_SND"
		"SORT256":
			return "SORT"
		"TRAIN256":
			return "TRAIN"
		"MATCH256":
			return "MATCH"
		"LABEL256":
			return "LABEL"
		"POPUP256":
			return "POPUP"
	return ""

func _on_tick_timeout():
	if play_state == 3:
		var events = _get_track_events(_active_track_index)
		if events.is_empty():
			play_state = 0
			track_finished.emit(_active_track_index)
			sequence_finished.emit(_active_track_index)
		else:
			_step_track(events)
	if waiting_audio_id > 0 and not SpeechQueue.is_playing():
		waiting_audio_id = 0
		_active_event_index = 0
		play_state = 2
