extends Node2D

signal track_finished(track_index: int)
signal sequence_finished(track_index: int)
signal event_stepped(event_index: int, event_data: Dictionary)
signal audio_triggered(audio_id: int)
signal custom_command(cmd_id: int, val_x: int, val_y: int, flags: int)
signal paused_at_hold(event_index: int)

const PALETTE_SHADER_CODE = "shader_type canvas_item;
uniform vec4 source_palette[256];
uniform vec4 target_palette[256];

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	if (tex_color.a < 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		float best_dist = 999.0;
		vec4 mapped_color = tex_color;
		for (int ii = 1; ii < 256; ii++) {
			vec3 diff = tex_color.rgb - source_palette[ii].rgb;
			float dist = dot(diff, diff);
			if (dist < best_dist) {
				best_dist = dist;
				mapped_color = target_palette[ii];
				if (dist < 0.00001) {
					break;
				}
			}
		}
		COLOR = vec4(mapped_color.rgb, tex_color.a);
	}
}
"

@export var default_fps: float = 10.0
@export var auto_play_audio: bool = true
@export var pause_on_hold: bool = false
@export var target_palette_id: int = 0

var cel_textures: Array[Texture2D] = []
var sheet_manifest: Dictionary = {}
var current_source: String = ""
var current_res_id: int = 0

var _cel_sprite: Sprite2D = null
var _cel_sprites: Array[Sprite2D] = []
var _tick_timer: Timer = null
var _tracks: Array = []
var _active_track_index: int = 0
var _active_event_index: int = 0
var _is_looping: bool = false
var _is_playing: bool = false
var _is_paused: bool = false
var _current_event: Dictionary = {}
var _base_offset: Vector2 = Vector2.ZERO
var _saved_label: int = 0
var _loop_start_index: int = 0
var _repeat_count: int = 0
var _loop_iterations: int = 0
var _waiting_audio_id: int = 0
var _actor_flag: int = 0
var _linked_actor: Node2D = null
var _palette_material: ShaderMaterial = null

func _ready():
	_cel_sprite = get_node_or_null("CelSprite")
	if _cel_sprite == null:
		_cel_sprite = Sprite2D.new()
		_cel_sprite.name = "CelSprite"
		_cel_sprite.centered = false
		add_child(_cel_sprite)
	_cel_sprites = [_cel_sprite]
	_tick_timer = Timer.new()
	_tick_timer.name = "TickTimer"
	_tick_timer.one_shot = false
	_tick_timer.wait_time = 1.0 / maxf(default_fps, 1.0)
	add_child(_tick_timer)
	_tick_timer.timeout.connect(_on_tick_timeout)

func load_sheet(source_name: String, res_id: int) -> bool:
	stop()
	current_source = source_name
	current_res_id = res_id
	sheet_manifest = GameData.get_sprite_manifest(source_name, res_id)
	cel_textures = GameData.get_sprite_cel_textures(source_name, res_id)
	_tracks = _parse_tracks_from_manifest(sheet_manifest)
	var meta_values = sheet_manifest.get("meta", [])
	if meta_values is Array and meta_values.size() > 0 and int(meta_values[0]) > 0:
		set_fps(float(meta_values[0]))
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

func _parse_tracks_from_manifest(manifest: Dictionary) -> Array:
	var track_hex = str(manifest.get("track_bytes", ""))
	var num_tracks = int(manifest.get("num_tracks", 0))
	if not track_hex.is_empty() and num_tracks > 0:
		var parsed_tracks = _decode_track_bytes(track_hex, num_tracks)
		if not parsed_tracks.is_empty():
			return parsed_tracks
	return manifest.get("tracks", [])

func _decode_track_bytes(track_hex: String, num_tracks: int) -> Array:
	var raw_bytes = track_hex.hex_decode()
	var byte_pos = num_tracks * 4
	if byte_pos > raw_bytes.size():
		return []
	var decoded_tracks: Array = []
	for track_idx in range(num_tracks):
		if byte_pos + 2 > raw_bytes.size():
			decoded_tracks.append({"track_index": track_idx, "events": []})
			continue
		var event_count = raw_bytes.decode_u16(byte_pos)
		byte_pos += 2
		var events: Array = []
		for event_idx in range(event_count):
			if byte_pos + 8 > raw_bytes.size():
				break
			var val_x = raw_bytes.decode_s16(byte_pos)
			var val_y = raw_bytes.decode_s16(byte_pos + 2)
			var cel_or_cmd = raw_bytes.decode_s16(byte_pos + 4)
			var flags_val = raw_bytes.decode_u16(byte_pos + 6)
			byte_pos += 8
			events.append({
				"x": val_x,
				"y": val_y,
				"cel_or_cmd": cel_or_cmd,
				"flags": flags_val
			})
		decoded_tracks.append({
			"track_index": track_idx,
			"events": events
		})
	return decoded_tracks

func get_track_count() -> int:
	return _tracks.size()

func get_cel_count() -> int:
	return cel_textures.size()

func get_current_event() -> Dictionary:
	return _current_event

func get_active_event_index() -> int:
	return _active_event_index

func show_cel(cel_index: int):
	_hide_extra_sprites(1)
	if _cel_sprite == null:
		return
	if cel_index >= 0 and cel_index < cel_textures.size():
		_cel_sprite.visible = true
		_cel_sprite.texture = cel_textures[cel_index]

func set_fps(fps_value: float):
	default_fps = maxf(fps_value, 1.0)
	if _tick_timer != null:
		_tick_timer.wait_time = 1.0 / default_fps

func play_track(track_index: int, loop: bool = false, fps_override: float = -1.0):
	if track_index < 0 or track_index >= _tracks.size():
		return
	_active_track_index = track_index
	_active_event_index = 0
	_is_looping = loop
	_is_playing = true
	_is_paused = false
	_base_offset = Vector2.ZERO
	_saved_label = 0
	_loop_start_index = 0
	_repeat_count = 0
	_loop_iterations = 0
	_waiting_audio_id = 0
	_actor_flag = 0
	if fps_override > 0.0:
		set_fps(fps_override)
	else:
		var meta_values = sheet_manifest.get("meta", [])
		if meta_values is Array and meta_values.size() > 0 and int(meta_values[0]) > 0:
			set_fps(float(meta_values[0]))
		else:
			set_fps(default_fps)
	var events = _get_track_events(_active_track_index)
	if events.is_empty():
		_is_playing = false
		if _tick_timer != null:
			_tick_timer.stop()
		track_finished.emit(_active_track_index)
		sequence_finished.emit(_active_track_index)
		return
	_step_track(events)
	if _is_playing and not _is_paused and _tick_timer != null:
		_tick_timer.start()

func resume():
	if not _is_playing or not _is_paused:
		return
	_is_paused = false
	var events = _get_track_events(_active_track_index)
	if not events.is_empty():
		_step_track(events)
	if _is_playing and not _is_paused and _tick_timer != null:
		_tick_timer.start()

func stop():
	_is_playing = false
	_is_paused = false
	_waiting_audio_id = 0
	if _tick_timer != null:
		_tick_timer.stop()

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
	var source_palette_id = int(sheet_manifest.get("palette_id", 0))
	if target_palette_id <= 0 or source_palette_id <= 0 or target_palette_id == source_palette_id:
		_palette_material = null
		for sprite_node in _cel_sprites:
			sprite_node.material = null
		return
	var source_colors = GameData.get_palette_colors(source_palette_id)
	var target_colors = GameData.get_palette_colors(target_palette_id)
	if source_colors.is_empty() or target_colors.is_empty():
		return
	if _palette_material == null:
		var shader = Shader.new()
		shader.code = PALETTE_SHADER_CODE
		_palette_material = ShaderMaterial.new()
		_palette_material.shader = shader
	_palette_material.set_shader_parameter("source_palette", source_colors)
	_palette_material.set_shader_parameter("target_palette", target_colors)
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
	var safety_steps = 0
	while safety_steps < 64:
		safety_steps += 1
		if _active_event_index < 0 or _active_event_index >= events.size():
			if _is_looping:
				_active_event_index = 0
				_loop_iterations += 1
			else:
				stop()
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
			return
		match cel_or_cmd:
			-1:
				if _is_looping:
					_active_event_index = 0
					_loop_iterations += 1
					return
				stop()
				track_finished.emit(_active_track_index)
				sequence_finished.emit(_active_track_index)
				return
			-2:
				_loop_iterations += 1
				if _is_looping:
					_active_event_index = 0
				else:
					stop()
					track_finished.emit(_active_track_index)
					sequence_finished.emit(_active_track_index)
					return
			-3:
				composite_count = maxi(val_x, 1)
				_active_event_index += 1
			-4:
				_active_event_index += 1
				if pause_on_hold and not _is_looping:
					_is_paused = true
					if _tick_timer != null:
						_tick_timer.stop()
					paused_at_hold.emit(_active_event_index)
					return
			-5:
				if val_x == _saved_label:
					_active_event_index = _loop_start_index
				else:
					var found_idx = _find_label_index(events, val_x)
					if found_idx >= 0:
						_active_event_index = found_idx
					else:
						_active_event_index += 1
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
				if val_x == 1 or val_x == 3 or val_x == 4:
					if (val_x == 1 or val_x == 4) and flags_val > 0:
						_trigger_embedded_audio(flags_val)
					if val_y >= 0 and val_y < _tracks.size():
						_active_track_index = val_y
						_active_event_index = 0
						events = _get_track_events(_active_track_index)
						continue
				_active_event_index += 1
			-11:
				_waiting_audio_id = val_x
				_trigger_embedded_audio(val_x)
				_active_event_index += 1
			-12:
				_active_event_index += 1
				return
			-13:
				_is_paused = false
				_active_event_index += 1
			-14:
				visible = false
				stop()
				track_finished.emit(_active_track_index)
				sequence_finished.emit(_active_track_index)
				return
			-15:
				_active_event_index += 1
			-16:
				_active_event_index = 0
				_waiting_audio_id = 0
				return
			-17:
				if _linked_actor != null:
					_linked_actor.position = position + Vector2(float(val_x), float(val_y))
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
				_waiting_audio_id = 0
				SpeechQueue.clear()
				_active_event_index += 1
			_:
				if cel_or_cmd < -499:
					custom_command.emit(cel_or_cmd, val_x, val_y, flags_val)
					if val_x > 0:
						_trigger_embedded_audio(val_x)
					else:
						_trigger_embedded_audio(-cel_or_cmd)
				_active_event_index += 1

func _find_label_index(events: Array, target_label: int) -> int:
	for event_idx in range(events.size()):
		var evt: Dictionary = events[event_idx]
		var cmd = int(evt.get("cel_or_cmd", 0))
		if cmd == -1:
			break
		if cmd == -7 or int(evt.get("x", 0)) == target_label:
			return event_idx
	return -1

func _trigger_embedded_audio(audio_id: int):
	audio_triggered.emit(audio_id)
	if auto_play_audio and audio_id > 0:
		var source_prefix = _map_sprite_source_to_audio_source(current_source)
		if not source_prefix.is_empty():
			var clip_key = source_prefix + ":" + str(audio_id)
			if GameData.get_audio_stream(clip_key) != null:
				SpeechQueue.enqueue(clip_key)
				return
		if GameData.get_audio_stream(audio_id) != null:
			SpeechQueue.enqueue(audio_id)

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
	if not _is_playing or _is_paused:
		return
	if _waiting_audio_id > 0 and not SpeechQueue.is_playing():
		_waiting_audio_id = 0
		if _is_looping:
			_active_event_index = 0
		else:
			stop()
			track_finished.emit(_active_track_index)
			sequence_finished.emit(_active_track_index)
			return
	var events = _get_track_events(_active_track_index)
	if events.is_empty():
		stop()
		track_finished.emit(_active_track_index)
		sequence_finished.emit(_active_track_index)
		return
	_step_track(events)
