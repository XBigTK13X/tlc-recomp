class_name RrkAnimationPlayer
extends Node2D

signal screen_event(value: int)
signal sequence_finished(sequence_name: String)
signal placement_entered(sequence_name: String, index: int)

enum Anchor { TOP_LEFT, RIGHT_EDGE, BOTTOM_EDGE, BOTTOM_RIGHT }
enum Mode { ABSOLUTE = 0, RELATIVE = 1, ORIGIN = 4 }
enum EventType { SOUND = 0, SCREEN = 1, DELAY = 2 }

const MAX_STEPS_PER_ADVANCE = 64

var sound_pool: TlcSoundPool = null
var frame_time_milliseconds = 125
var loops = false
var rewinds = false
var anchor = Anchor.TOP_LEFT
var sequences: Dictionary = {}
var cel_regions: Array[Rect2i] = []
var atlas_image: Image = null
var atlas_texture: Texture2D = null
var sequence_name = ""
var placement_index = 0
var mirrored = false
var anchor_origin = Vector2i.ZERO
var cel_origin = Vector2i.ZERO
var current_cel = -1
var playing = false
var paused = false
var sound_handle = TlcSoundPool.NO_HANDLE

var _sprite: Sprite2D
var _remaining_milliseconds = 0
var _placements: Array = []
var _events: Array = []
var _mode = Mode.ABSOLUTE
var _placed_position = Vector2i.ZERO

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.use_parent_material = true
	_sprite.visible = false
	add_child(_sprite)

func load_sheet(description: Dictionary, image: Image) -> void:
	frame_time_milliseconds = int(description.frame_time)
	loops = bool(description.loops)
	rewinds = bool(description.rewinds)
	anchor = int(description.anchor)
	sequences = description.sequences
	cel_regions.clear()
	for cel_data in description.cels:
		cel_regions.append(Rect2i(int(cel_data.atlas_x), int(cel_data.atlas_y), int(cel_data.width), int(cel_data.height)))
	atlas_image = image
	atlas_texture = ImageTexture.create_from_image(image)
	_sprite.texture = atlas_texture
	stop()

func has_sequence(name_to_find: String) -> bool:
	return sequences.has(name_to_find)

func set_placed_position(point: Vector2i) -> void:
	_placed_position = point
	_apply_cel()

func placed_position() -> Vector2i:
	return _placed_position

func play_sequence(name_to_play: String) -> bool:
	if not sequences.has(name_to_play):
		return false
	var sequence: Dictionary = sequences[name_to_play]
	sequence_name = name_to_play
	_placements = sequence.placements
	_events = sequence.get("events", [])
	_mode = int(sequence.get("mode", Mode.ABSOLUTE))
	anchor_origin = _placed_position
	placement_index = 0
	playing = not _placements.is_empty()
	_remaining_milliseconds = 0
	if playing:
		_enter_placement(true)
	return playing

func show_cel(cel_index: int) -> void:
	if cel_index < 0 or cel_index >= cel_regions.size():
		return
	playing = false
	current_cel = cel_index
	_apply_cel()

func stop() -> void:
	playing = false
	sequence_name = ""
	_placements = []
	_events = []
	_sprite.visible = false
	current_cel = -1

func pause() -> void:
	paused = true

func resume() -> void:
	paused = false

func _process(delta: float) -> void:
	advance(int(round(delta * 1000.0)))

func advance(milliseconds: int) -> void:
	if not playing or paused or frame_time_milliseconds <= 0:
		return
	_remaining_milliseconds -= milliseconds
	var steps = 0
	while playing and _remaining_milliseconds <= 0 and steps < MAX_STEPS_PER_ADVANCE:
		steps += 1
		_step()

func _step() -> void:
	var next_index = placement_index + 1
	if next_index >= _placements.size():
		if loops:
			placement_index = 0
		elif rewinds:
			placement_index = 0
			_enter_placement(false)
			_finish()
			return
		else:
			_finish()
			return
	else:
		placement_index = next_index
	_enter_placement(true)

func _finish() -> void:
	var finished_name = sequence_name
	playing = false
	sequence_finished.emit(finished_name)

func _enter_placement(fire_events: bool) -> void:
	var placement: Dictionary = _placements[placement_index]
	var offset = Vector2i(int(placement.x), int(placement.y))
	match _mode:
		Mode.ABSOLUTE:
			_placed_position = offset
		Mode.RELATIVE:
			_placed_position += offset
		Mode.ORIGIN:
			_placed_position = anchor_origin + offset
	if bool(placement.get("flip", false)):
		mirrored = not mirrored
	var frame = int(placement.frame)
	if frame >= 0 and frame < cel_regions.size():
		current_cel = frame
	_apply_cel()
	_remaining_milliseconds += frame_time_milliseconds * (1 + int(placement.get("extra", 0)))
	if fire_events:
		_fire_events()
		placement_entered.emit(sequence_name, placement_index)

func _fire_events() -> void:
	for event in _events:
		if int(event.frame) != placement_index:
			continue
		match int(event.type):
			EventType.SOUND:
				if sound_pool != null:
					sound_handle = sound_pool.play(str(event.sound))
			EventType.SCREEN:
				screen_event.emit(int(event.value))
			EventType.DELAY:
				_remaining_milliseconds += int(event.value)

func _anchored_position() -> Vector2i:
	var result = _placed_position
	if current_cel < 0:
		return result
	var size = cel_regions[current_cel].size
	if anchor == Anchor.RIGHT_EDGE or anchor == Anchor.BOTTOM_RIGHT:
		result.x -= size.x
	if anchor == Anchor.BOTTOM_EDGE or anchor == Anchor.BOTTOM_RIGHT:
		result.y -= size.y
	return result

func _apply_cel() -> void:
	if current_cel < 0:
		_sprite.visible = false
		return
	_sprite.visible = true
	_sprite.region_rect = Rect2(cel_regions[current_cel])
	_sprite.flip_h = mirrored
	cel_origin = _anchored_position()
	_sprite.position = Vector2(cel_origin)

func current_cel_pixel(point: Vector2) -> bool:
	if current_cel < 0 or atlas_image == null:
		return false
	var local = Vector2i((point - position).floor()) - cel_origin
	var region = cel_regions[current_cel]
	if local.x < 0 or local.y < 0 or local.x >= region.size.x or local.y >= region.size.y:
		return false
	var source_x = region.size.x - 1 - local.x if mirrored else local.x
	return atlas_image.get_pixel(region.position.x + source_x, region.position.y + local.y).a > 0.0
