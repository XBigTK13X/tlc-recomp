class_name TlcStage
extends Node2D

const NATIVE_SIZE = Vector2i(512, 384)
const TEXT_Z_OFFSET = 700
const OVERLAY_NODE_Z_OFFSET = 950
const TOP_Z_INDEX = RenderingServer.CANVAS_ITEM_Z_MAX
const PALETTE_SHADER = preload("res://engine/tlc/indexed_palette.gdshader")

var pack: TlcPack
var native_size = NATIVE_SIZE
var draws_cels_past_edges = false
var newer_underneath_on_equal_layer = false
var orders_equal_layers_by_layer_set = false
var elapsed_milliseconds = 0
var palette_key = ""
var background_key = ""
var sound_channel = null
var random = RandomNumberGenerator.new()
var palette_material: ShaderMaterial
var background: Sprite2D
var stamp_layer: Node2D
var actor_layer: Node2D
var text_layer: Node2D
var hotspot_layer: Node2D
var actor_step_milliseconds = TlcSequence.MILLISECONDS_PER_TICK
var _milliseconds_since_step = 0
var _layer_set_count = 0
var _clock: TlcClock = null
var _actors: Array[TlcActor] = []
var _active_actors: Array[TlcActor] = []
var _stamps: Dictionary = {}
var _text_layers: Dictionary = {}

static func create(stage_pack: TlcPack) -> TlcStage:
	var stage = TlcStage.new()
	stage.pack = stage_pack
	return stage

func _init() -> void:
	name = "TlcStage"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	palette_material = ShaderMaterial.new()
	palette_material.shader = PALETTE_SHADER
	material = palette_material
	background = Sprite2D.new()
	background.name = "Background"
	background.centered = false
	background.use_parent_material = true
	add_child(background)
	stamp_layer = _add_layer("Stamps")
	actor_layer = _add_layer("Actors")
	text_layer = _add_text_layer(0)
	hotspot_layer = _add_layer("Hotspots")
	hotspot_layer.z_index = TOP_Z_INDEX

func _exit_tree() -> void:
	detach_clock()

func set_palette(key: String) -> bool:
	var texture = pack.palette_texture(key) if pack != null else null
	if texture == null:
		push_error("TlcStage: palette " + key + " is not in the pack")
		return false
	palette_key = key
	set_palette_texture(texture)
	return true

func set_palette_texture(texture: Texture2D) -> void:
	palette_material.set_shader_parameter("palette_texture", texture)

func set_background(key: String) -> bool:
	var texture = pack.background_texture(key) if pack != null else null
	if texture == null:
		push_error("TlcStage: background " + key + " is not in the pack")
		return false
	background_key = key
	set_background_texture(texture)
	return true

func set_background_texture(texture: Texture2D) -> void:
	background.texture = texture
	clear_stamped_cels()

func stamp_cel(sheet: TlcAnimationSheet, cel_index: int, cel_position: Vector2i) -> void:
	var stamp_key = [sheet.atlas_texture, sheet.cel_regions[cel_index], cel_position]
	if _stamps.has(stamp_key):
		stamp_layer.move_child(_stamps[stamp_key], -1)
		return
	var sprite = Sprite2D.new()
	sprite.centered = false
	sprite.region_enabled = true
	sprite.use_parent_material = true
	sprite.texture = sheet.atlas_texture
	sprite.region_rect = Rect2(sheet.cel_regions[cel_index])
	sprite.position = Vector2(cel_position)
	_stamps[stamp_key] = sprite
	stamp_layer.add_child(sprite)

func stamped_cels() -> Array[Sprite2D]:
	var result: Array[Sprite2D] = []
	result.assign(stamp_layer.get_children())
	return result

func clear_stamped_cels() -> void:
	for sprite in _stamps.values():
		sprite.free()
	_stamps.clear()

func create_actor(sheet_key: String, layer: int) -> TlcActor:
	var sheet = pack.sheet(sheet_key) if pack != null else null
	if sheet == null:
		push_error("TlcStage: sheet " + sheet_key + " is not in the pack")
		return null
	var actor = TlcActor.new()
	actor.name = sheet_key.replace(":", "_")
	actor.load_sheet(sheet)
	return add_actor(actor, layer)

func add_actor(actor: TlcActor, layer: int) -> TlcActor:
	actor.stage = self
	actor.layer = layer
	actor.use_parent_material = true
	_actors.append(actor)
	actor_layer.add_child(actor)
	return actor

func create_text_label(font_key: String, text: String, ink: int, point: Vector2i, alignment: TlcTextLabel.Alignment = TlcTextLabel.Alignment.LEFT, layer_base: int = 0) -> TlcTextLabel:
	var font = pack.font(font_key) if pack != null else null
	if font == null:
		push_error("TlcStage: font " + font_key + " is not in the pack")
		return null
	return add_text_label(TlcTextLabel.create(font, text, ink, point, alignment), layer_base)

func add_text_label(label: TlcTextLabel, layer_base: int = 0) -> TlcTextLabel:
	text_layer_at(layer_base).add_child(label)
	return label

func text_layer_at(layer_base: int) -> Node2D:
	return _text_layers[layer_base]

func open_overlay_layer(layer_base: int) -> void:
	_add_text_layer(layer_base)
	_apply_draw_order()

func close_overlay_layer(layer_base: int) -> void:
	_text_layers[layer_base].free()
	_text_layers.erase(layer_base)
	_apply_draw_order()

func add_overlay_node(node: Node2D, layer_base: int = 0) -> void:
	node.use_parent_material = true
	node.z_index = layer_base + OVERLAY_NODE_Z_OFFSET
	add_child(node)

func add_background_label(label: TlcTextLabel) -> TlcTextLabel:
	label.use_parent_material = true
	background.add_child(label)
	return label

func remove_text_label(label: TlcTextLabel) -> void:
	var parent = label.get_parent()
	if parent == background or _text_layers.values().has(parent):
		parent.remove_child(label)

func remove_actor(actor: TlcActor) -> void:
	deactivate_actor(actor)
	_actors.erase(actor)
	if actor.get_parent() == actor_layer:
		actor_layer.remove_child(actor)
	actor.stage = null

func actors() -> Array[TlcActor]:
	return _actors

func active_actors() -> Array[TlcActor]:
	return _active_actors

func is_actor_active(actor: TlcActor) -> bool:
	return _active_actors.has(actor)

func activate_actor(actor: TlcActor) -> void:
	if _active_actors.has(actor):
		return
	_insert_in_layer_order(actor)

func deactivate_actor(actor: TlcActor) -> void:
	_active_actors.erase(actor)
	_apply_draw_order()

func change_actor_layer(actor: TlcActor) -> void:
	_layer_set_count += 1
	actor.layer_serial = _layer_set_count
	if not _active_actors.has(actor):
		return
	_active_actors.erase(actor)
	_insert_in_layer_order(actor)

func attach_clock(clock: TlcClock) -> void:
	detach_clock()
	_clock = clock
	_clock.actors_stepping.connect(_on_actors_stepping)
	_clock.advanced.connect(advance_actors)

func detach_clock() -> void:
	if _clock != null and _clock.actors_stepping.is_connected(_on_actors_stepping):
		_clock.actors_stepping.disconnect(_on_actors_stepping)
		_clock.advanced.disconnect(advance_actors)
	_clock = null

func set_actor_step_ticks(count: int) -> void:
	set_actor_step_milliseconds(count * TlcSequence.MILLISECONDS_PER_TICK)

func set_actor_step_milliseconds(milliseconds: int) -> void:
	actor_step_milliseconds = maxi(milliseconds, TlcSequence.MILLISECONDS_PER_TICK)
	_milliseconds_since_step = 0

func step_actors() -> void:
	for actor in _actors:
		actor.apply_pending_erase()
	for actor in _active_actors.duplicate():
		if actor.steps_on_ticks() and _active_actors.has(actor):
			actor.step()
	_apply_draw_order()

func advance_actors(milliseconds: int) -> void:
	elapsed_milliseconds += milliseconds
	for actor in _active_actors.duplicate():
		if _active_actors.has(actor) and not actor.steps_on_ticks():
			actor.advance(milliseconds)

func _on_actors_stepping(_tick_index: int) -> void:
	_milliseconds_since_step += TlcSequence.MILLISECONDS_PER_TICK
	if _milliseconds_since_step < actor_step_milliseconds:
		return
	_milliseconds_since_step -= actor_step_milliseconds
	step_actors()

func _insert_in_layer_order(actor: TlcActor) -> void:
	var insert_index = _active_actors.size()
	for ii in _active_actors.size():
		var other = _active_actors[ii]
		if other.layer > actor.layer or (other.layer == actor.layer and _goes_under_equal(actor, other)):
			insert_index = ii
			break
	_active_actors.insert(insert_index, actor)
	_apply_draw_order()

func _goes_under_equal(actor: TlcActor, other: TlcActor) -> bool:
	if orders_equal_layers_by_layer_set:
		return actor.layer_serial < other.layer_serial
	return newer_underneath_on_equal_layer

func _apply_draw_order() -> void:
	for ii in _active_actors.size():
		_active_actors[ii].z_index = _open_layer_base(_active_actors[ii].layer) + ii

func _open_layer_base(layer: int) -> int:
	var result = 0
	for layer_base in _text_layers:
		if layer_base <= layer:
			result = maxi(result, layer_base)
	return result

func _add_text_layer(layer_base: int) -> Node2D:
	var layer = _add_layer("Text" + str(layer_base))
	layer.z_index = layer_base + TEXT_Z_OFFSET
	_text_layers[layer_base] = layer
	return layer

func _add_layer(layer_name: String) -> Node2D:
	var layer = Node2D.new()
	layer.name = layer_name
	layer.use_parent_material = true
	add_child(layer)
	return layer
