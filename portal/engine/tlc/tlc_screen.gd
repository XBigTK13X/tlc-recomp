class_name TlcScreen
extends Node

const ANYWHERE_ZONE = "anywhere"

var flow: TlcScreenFlow = null
var stage: TlcStage = null
var sequence: TlcSequence = null
var hotspots: TlcHotspotLayer = null
var held_controls: TlcHeldControls = null
var freezes_screens_below = false
var layer_base = 0
var _actors: Array[TlcActor] = []
var _text_labels: Array[TlcTextLabel] = []
var _widgets: Array[Node2D] = []

func enter() -> void:
	pass

func exit() -> void:
	pass

func on_tick() -> void:
	pass

func on_advance(_milliseconds: int) -> void:
	pass

func on_hotspot(_spot_name: String) -> void:
	pass

func on_key(_keycode: Key) -> void:
	pass

func on_key_released(_keycode: Key) -> void:
	pass

func on_character(_character: String) -> void:
	pass

func on_key_event(_event: InputEventKey) -> bool:
	return false

func on_pointer(_event: InputEventMouse) -> bool:
	return false

func inert_spots() -> Array:
	return []

func zone_at(point: Vector2i) -> String:
	var control = held_controls.control_at(Vector2(point))
	if control != "":
		return control
	var spot = hotspots.spot_at(Vector2(point))
	if spot == "" or inert_spots().has(spot):
		return ""
	return ANYWHERE_ZONE if hotspots.covers(spot, Rect2i(Vector2i.ZERO, stage.native_size)) else spot

func start_script(script: Callable) -> void:
	if await sequence.wait_ticks(1):
		script.call()

func sound_channel():
	return stage.sound_channel if stage != null else null

func create_actor(sheet_key: String, layer: int) -> TlcActor:
	var actor = stage.create_actor(sheet_key, layer_base + layer)
	if actor != null:
		_actors.append(actor)
	return actor

func add_actor(actor: TlcActor, layer: int) -> TlcActor:
	stage.add_actor(actor, layer_base + layer)
	_actors.append(actor)
	return actor

func actors() -> Array[TlcActor]:
	return _actors

func text_layer() -> Node2D:
	return stage.text_layer_at(layer_base)

func create_text_label(font_key: String, text: String, ink: int, point: Vector2i, alignment: TlcTextLabel.Alignment = TlcTextLabel.Alignment.LEFT) -> TlcTextLabel:
	var label = stage.create_text_label(font_key, text, ink, point, alignment, layer_base)
	if label != null:
		_text_labels.append(label)
	return label

func add_text_label(label: TlcTextLabel) -> TlcTextLabel:
	stage.add_text_label(label, layer_base)
	_text_labels.append(label)
	return label

func add_background_label(label: TlcTextLabel) -> TlcTextLabel:
	stage.add_background_label(label)
	_text_labels.append(label)
	return label

func add_widget(widget: Node2D) -> Node2D:
	text_layer().add_child(widget)
	_widgets.append(widget)
	return widget

func release_widget(widget: Node2D) -> void:
	if widget == null or not _widgets.has(widget):
		return
	_widgets.erase(widget)
	text_layer().remove_child(widget)
	widget.free()

func set_frozen(frozen: bool) -> void:
	for actor in _actors:
		actor.frozen = frozen

func release_actor(actor: TlcActor) -> void:
	if actor == null or not _actors.has(actor):
		return
	_actors.erase(actor)
	stage.remove_actor(actor)
	actor.free()

func release_text_label(label: TlcTextLabel) -> void:
	if label == null or not _text_labels.has(label):
		return
	_text_labels.erase(label)
	stage.remove_text_label(label)
	label.free()

func release_owned_nodes() -> void:
	for actor in _actors:
		stage.remove_actor(actor)
		actor.free()
	_actors.clear()
	for label in _text_labels:
		stage.remove_text_label(label)
		label.free()
	_text_labels.clear()
	for widget in _widgets:
		text_layer().remove_child(widget)
		widget.free()
	_widgets.clear()
